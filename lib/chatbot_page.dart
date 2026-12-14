import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart' as audio;

import 'agent_assistant_service.dart';
import 'models/agent_draft.dart';
import 'widgets/agent_draft_card.dart';
import 'widgets/agent_bill_draft_card.dart';
import 'ai_features_service.dart';
import 'language_provider.dart';
import 'live_translated_text.dart';
import 'retail_mind_promo_player_page.dart';

class ChatbotPage extends StatefulWidget {
  const ChatbotPage({super.key});

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  static const Color _ink = Color(0xFF172554);
  static const Color _muted = Color(0xFF64748B);
  static const Color _primary = Color(0xFF4F46E5);

  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<Map<String, dynamic>> _messages = [
    {
      'msg': "Hello! I'm your Retail Mind assistant. Ask me how to use the app or get help with a shop task.",
      'isMe': false,
    },
  ];

  static const List<String> _suggestions = [
    'How do I create a bill?',
    'How can I add a product?',
    'How do I reset my password?',
    'Show my sales today',
  ];

  final audio.Record _audioRecorder = audio.Record();
  final AudioPlayer _assistantAudioPlayer = AudioPlayer();
  String? _speakingMessage;
  StreamSubscription<void>? _speechCompleteSubscription;
  Timer? _recordingLimitTimer;
  bool _isRecording = false;
  bool _isSending = false;
  bool _isLoadingAgent = true;
  bool _agentEnabled = false;
  bool _voiceEnabled = false;
  bool _actionsEnabled = false;
  String? _conversationId;
  String? _agentStatusMessage;
  bool _hasRestoredConversation = false;
  final List<Map<String, dynamic>> _pendingActions = [];
  Map<String, dynamic>? _activeBillDraft;
  bool _billDraftBusy = false;
  final List<AgentDraft> _activeDrafts = [];
  final Set<String> _busyActionIds = {};
  final Set<String> _busyDraftIds = {};
  final Map<String, TextEditingController> _attendancePinControllers = {};

  @override
  void initState() {
    super.initState();
    _speechCompleteSubscription =
        _assistantAudioPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _speakingMessage = null);
    });
    _loadGreeting();
    _loadAgentCapabilities();
  }

  Future<void> _loadAgentCapabilities() async {
    try {
      final capabilities = await AgentAssistantService.getCapabilities();
      final enabled = capabilities['execution_enabled'] == true;
      final access = capabilities['access'] is Map
          ? Map<String, dynamic>.from(capabilities['access'] as Map)
          : <String, dynamic>{};
      final voiceEnabled = access['voice_enabled'] == true;
      final actionsEnabled = access['actions_enabled'] == true;
      final status = (capabilities['status'] ?? '').toString();
      final plan = capabilities['plan'] is Map
          ? Map<String, dynamic>.from(capabilities['plan'] as Map)
          : <String, dynamic>{};
      final planName = (plan['plan_name'] ?? 'your current plan').toString();
      String? statusMessage;
      if (!enabled) {
        if (status == 'platform_disabled') {
          statusMessage = 'Retail Mind AI is not enabled by the platform yet. Your saved shop preferences will take effect once platform setup is complete.';
        } else if (status == 'provider_configuration_missing') {
          statusMessage = 'The Retail Mind AI provider is not configured on the platform yet.';
        } else if (status == 'plan_required') {
          statusMessage = 'The shop assistant is not included in $planName. Open Agent Control Center to review your plan.';
        } else if (status == 'owner_disabled') {
          statusMessage = 'The AI assistant is switched off for this shop. Open Agent Control Center to enable it.';
        } else {
          statusMessage = 'The Retail Mind AI assistant is currently unavailable.';
        }
      }

      var pending = <Map<String, dynamic>>[];
      var restoredDrafts = <AgentDraft>[];
      Map<String, dynamic>? latestConversation;
      if (enabled) {
        if (actionsEnabled) {
          try {
            pending = await AgentAssistantService.getPendingActions();
          } catch (_) {
            // The chat remains usable if the pending-action list is temporarily unavailable.
          }
        }
        try {
          restoredDrafts = await AgentAssistantService.listDrafts();
        } catch (_) {
          restoredDrafts = await AgentAssistantService.loadOfflineDrafts();
        }
        try {
          latestConversation = await AgentAssistantService.getLatestConversation();
        } catch (_) {
          // A failed history restore must not disable new assistant requests.
        }
      }
      if (!mounted) return;
      setState(() {
        _pendingActions
          ..clear()
          ..addAll(pending);
        if (enabled) {
          _activeDrafts
            ..clear()
            ..addAll(restoredDrafts);
        }
        if (latestConversation != null) {
          _conversationId =
              latestConversation['conversation_id']?.toString();
          final history = latestConversation['messages'];
          if (history is List) {
            final restored = history
                .whereType<Map>()
                .map((item) => <String, dynamic>{
                      'msg': (item['content'] ?? '').toString(),
                      'isMe': item['role'] == 'user',
                    })
                .where((item) => (item['msg'] as String).isNotEmpty)
                .toList();
            if (restored.isNotEmpty) {
              _messages
                ..clear()
                ..addAll(restored);
              _hasRestoredConversation = true;
            }
          }
        }
        _agentEnabled = enabled;
        _voiceEnabled = voiceEnabled;
        _actionsEnabled = actionsEnabled;
        _isLoadingAgent = false;
        _agentStatusMessage = statusMessage;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _agentEnabled = false;
        _voiceEnabled = false;
        _actionsEnabled = false;
        _isLoadingAgent = false;
        _agentStatusMessage = error.toString();
      });
    }
  }

  Future<void> _loadGreeting() async {
    final greeting = await ChatbotContextService.getPersonalizedGreeting();
    if (!mounted) return;
    if (_hasRestoredConversation) return;
    setState(() {
      _messages[0] = {'msg': greeting, 'isMe': false};
    });
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _startAgentRecording() async {
    if (!_voiceEnabled || _isSending || _isRecording) return;
    String? pendingPath;
    try {
      final hasPermission = await _audioRecorder.hasPermission();
      if (!hasPermission) {
        throw const AgentAssistantException(
          'Microphone permission is required for voice input.',
        );
      }
      // Native recorders write to a temporary file. The record package's
      // Web implementation returns an in-memory blob URL from stop(), so it
      // must not be given a path_provider filesystem path in the browser.
      if (!kIsWeb) {
        final directory = await getTemporaryDirectory();
        pendingPath = p.join(
          directory.path,
          'retail_mind_agent_${DateTime.now().microsecondsSinceEpoch}.m4a',
        );
      }
      await _audioRecorder.start(
        path: pendingPath,
        bitRate: 96000,
      );
      if (!mounted) {
        await _audioRecorder.stop();
        return;
      }
      setState(() {
        _isRecording = true;
        _msgController.clear();
      });
      _recordingLimitTimer?.cancel();
      _recordingLimitTimer = Timer(const Duration(seconds: 50), () {
        if (mounted && _isRecording) {
          _stopAgentRecording();
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Listening… tap the microphone again when you finish.'),
          duration: Duration(seconds: 3),
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _isRecording = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }

  Future<void> _stopAgentRecording() async {
    if (!_isRecording || _isSending) return;
    _recordingLimitTimer?.cancel();
    String? recordingPath;
    try {
      recordingPath = await _audioRecorder.stop();
    } catch (_) {
      recordingPath = null;
    }

    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _isSending = true;
    });
    _scrollToLatest();

    try {
      if (recordingPath == null) {
        throw const AgentAssistantException(
          'The voice recording could not be saved. Please try again.',
        );
      }
      final languageCode =
          context.read<LanguageProvider>().locale.languageCode;
      final response = await AgentAssistantService.sendVoice(
        recordingPath,
        conversationId: _conversationId,
        languageCode: languageCode,
      );
      if (!mounted) return;
      final assistantReply = response.answer.trim().isEmpty
          ? 'I could not complete that voice request. Please try again.'
          : response.answer.trim();
      setState(() {
        _conversationId = response.conversationId.isEmpty
            ? _conversationId
            : response.conversationId;
        final transcript = response.transcript?.trim() ?? '';
        if (transcript.isNotEmpty) {
          _messages.add({'msg': '🎙️ ' + transcript, 'isMe': true});
        }
        _messages.add({
          'msg': assistantReply,
          'isMe': false,
        });
        for (final action in response.pendingActions) {
          final actionId = action['action_id']?.toString();
          if (actionId != null &&
              actionId.isNotEmpty &&
              !_pendingActions.any((item) => item['action_id'] == actionId)) {
            _pendingActions.add(action);
          }
        }
        if (response.billDraft != null) {
          _activeBillDraft = {
            ...response.billDraft!,
            'conversation_id': response.conversationId,
          };
        } else if (response.pendingActions.isNotEmpty) {
          _activeBillDraft = null;
        }
        if (response.draft != null) {
          _upsertDraft(AgentDraft.fromJson(response.draft!));
        }
      });

      // Voice conversations should feel like a spoken back-and-forth:
      // automatically play the answer in the same account-selected language.
      // Typed chat remains silent; the user can still tap the speaker icon.
      if (mounted && assistantReply.isNotEmpty) {
        await _speakAgentMessage(assistantReply);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (error is AgentAssistantException &&
            error.conversationId?.isNotEmpty == true) {
          _conversationId = error.conversationId;
        }
        _messages.add({'msg': error.toString(), 'isMe': false});
      });
    } finally {
      if (mounted) setState(() => _isSending = false);
      _scrollToLatest();
    }
  }

  Future<void> _sendMessage({String? suggestedMessage}) async {
    if (_isSending || !_agentEnabled) return;
    final text = (suggestedMessage ?? _msgController.text).trim();
    if (text.isEmpty) return;

    final languageCode = context.read<LanguageProvider>().locale.languageCode;
    setState(() {
      _messages.add({'msg': text, 'isMe': true});
      _msgController.clear();
      _isSending = true;
    });
    _scrollToLatest();

    try {
      final response = await AgentAssistantService.sendMessage(
        text,
        conversationId: _conversationId,
        languageCode: languageCode,
      );
      if (!mounted) return;
      setState(() {
        _conversationId = response.conversationId.isEmpty
            ? _conversationId
            : response.conversationId;
        _messages.add({
          'msg': response.answer.isEmpty
              ? 'I could not complete that request. Please try again.'
              : response.answer,
          'isMe': false,
        });
        for (final action in response.pendingActions) {
          final actionId = action['action_id']?.toString();
          if (actionId != null &&
              actionId.isNotEmpty &&
              !_pendingActions.any((item) => item['action_id'] == actionId)) {
            _pendingActions.add(action);
          }
        }
        if (response.billDraft != null) {
          _activeBillDraft = {
            ...response.billDraft!,
            'conversation_id': response.conversationId,
          };
        } else if (response.pendingActions.isNotEmpty) {
          _activeBillDraft = null;
        }
        if (response.draft != null) {
          _upsertDraft(AgentDraft.fromJson(response.draft!));
        }
        _isSending = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (error is AgentAssistantException &&
            error.conversationId?.isNotEmpty == true) {
          _conversationId = error.conversationId;
        }
        _messages.add({'msg': error.toString(), 'isMe': false});
        _isSending = false;
      });
    }
    _scrollToLatest();
  }

  Future<void> _speakAgentMessage(String text) async {
    if (!_voiceEnabled) return;
    final cleanText = text.trim();
    if (cleanText.isEmpty) return;
    if (_speakingMessage == cleanText) {
      await _assistantAudioPlayer.stop();
      if (mounted) setState(() => _speakingMessage = null);
      return;
    }
    try {
      await _assistantAudioPlayer.stop();
      if (!mounted) return;
      setState(() => _speakingMessage = cleanText);
      final languageCode =
          context.read<LanguageProvider>().locale.languageCode;
      final bytes = await AgentAssistantService.synthesizeSpeech(
        cleanText,
        languageCode: languageCode,
      );
      if (!mounted || _speakingMessage != cleanText) return;
      await _assistantAudioPlayer.play(BytesSource(bytes));
    } catch (error) {
      if (!mounted) return;
      setState(() => _speakingMessage = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Speech playback is unavailable: $error')),
      );
    }
  }

  Future<void> _confirmPendingAction(
    Map<String, dynamic> action, {
    String? workerPin,
  }) async {
    if (!_actionsEnabled) return;
    final actionId = action['action_id']?.toString() ?? '';
    final previewHash = action['preview_hash']?.toString() ?? '';
    final preview = action['preview'] is Map
        ? Map<String, dynamic>.from(action['preview'] as Map)
        : <String, dynamic>{};
    final operation = (preview['operation'] ?? action['action_type'] ?? '')
        .toString()
        .toUpperCase();
    final requiresWorkerPin =
        operation == 'UPDATE_ATTENDANCE' || operation == 'ATTENDANCE_RECORD';
    final cleanPin = (workerPin ?? '').trim();
    if (requiresWorkerPin && !RegExp(r'^[0-9]{4}$').hasMatch(cleanPin)) {
      return;
    }
    if (actionId.isEmpty || previewHash.isEmpty ||
        _busyActionIds.contains(actionId)) {
      return;
    }

    setState(() => _busyActionIds.add(actionId));
    try {
      final result = await AgentAssistantService.confirmAction(
        actionId: actionId,
        previewHash: previewHash,
        workerPin: requiresWorkerPin ? cleanPin : null,
      );
      if (!mounted) return;
      setState(() {
        _pendingActions.removeWhere((item) => item['action_id'] == actionId);
        final pinController = _attendancePinControllers.remove(actionId);
        pinController?.clear();
        pinController?.dispose();
        final message = (result['message'] ?? '').toString().trim();
        _messages.add({
          'msg': message.isNotEmpty
              ? message
              : 'The confirmed action was processed. Refresh the relevant Retail Mind screen to verify the latest data.',
          'isMe': false,
        });
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        // Do not retain a PIN after a failed verification attempt.
        _attendancePinControllers[actionId]?.clear();
        _messages.add({'msg': error.toString(), 'isMe': false});
      });
    } finally {
      if (mounted) {
        setState(() => _busyActionIds.remove(actionId));
      }
      _scrollToLatest();
    }
  }

  Future<void> _cancelPendingAction(Map<String, dynamic> action) async {
    final actionId = action['action_id']?.toString() ?? '';
    if (actionId.isEmpty || _busyActionIds.contains(actionId)) return;

    setState(() => _busyActionIds.add(actionId));
    try {
      await AgentAssistantService.cancelAction(actionId: actionId);
      if (!mounted) return;
      setState(() {
        _pendingActions.removeWhere((item) => item['action_id'] == actionId);
        final pinController = _attendancePinControllers.remove(actionId);
        pinController?.clear();
        pinController?.dispose();
        _messages.add({
          'msg': 'The pending action was cancelled. No business data was changed.',
          'isMe': false,
        });
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add({'msg': error.toString(), 'isMe': false});
      });
    } finally {
      if (mounted) {
        setState(() => _busyActionIds.remove(actionId));
      }
      _scrollToLatest();
    }
  }

  void _upsertDraft(AgentDraft updated) {
    if (updated.draftId.trim().isEmpty) return;
    _activeDrafts.removeWhere((d) => d.draftId == updated.draftId);
    if (updated.status != 'executed' &&
        updated.status != 'cancelled' &&
        updated.status != 'expired') {
      _activeDrafts.add(updated);
    }
    unawaited(AgentAssistantService.cacheOfflineDrafts(_activeDrafts));
  }

  Future<void> _saveDraft(
    AgentDraft draft,
    Map<String, dynamic> values,
    List<Map<String, dynamic>>? items,
  ) async {
    if (draft.isOfflineOnly || draft.draftId.trim().isEmpty ||
        _busyDraftIds.contains(draft.draftId)) return;
    setState(() => _busyDraftIds.add(draft.draftId));
    try {
      final updated = await AgentAssistantService.updateDraft(
        draftId: draft.draftId,
        values: values,
        items: items,
      );
      if (!mounted) return;
      setState(() => _upsertDraft(updated));
    } catch (error) {
      if (!mounted) return;
      setState(() => _messages.add({'msg': error.toString(), 'isMe': false}));
    } finally {
      if (mounted) setState(() => _busyDraftIds.remove(draft.draftId));
      _scrollToLatest();
    }
  }

  Future<void> _validateDraft(
    AgentDraft draft,
    Map<String, dynamic> values,
    List<Map<String, dynamic>>? items,
  ) async {
    if (draft.isOfflineOnly || draft.draftId.trim().isEmpty ||
        _busyDraftIds.contains(draft.draftId)) return;
    setState(() => _busyDraftIds.add(draft.draftId));
    try {
      await AgentAssistantService.updateDraft(
        draftId: draft.draftId,
        values: values,
        items: items,
      );
      final validated = await AgentAssistantService.validateDraft(draft.draftId);
      if (!mounted) return;
      setState(() => _upsertDraft(validated));
    } catch (error) {
      if (!mounted) return;
      setState(() => _messages.add({'msg': error.toString(), 'isMe': false}));
    } finally {
      if (mounted) setState(() => _busyDraftIds.remove(draft.draftId));
      _scrollToLatest();
    }
  }

  Future<void> _approveAndExecuteDraft(
    AgentDraft draft,
    Map<String, dynamic> values,
    List<Map<String, dynamic>>? items,
  ) async {
    if (!_actionsEnabled || draft.isOfflineOnly || draft.draftId.trim().isEmpty ||
        _busyDraftIds.contains(draft.draftId)) return;
    setState(() => _busyDraftIds.add(draft.draftId));
    try {
      // Refresh persisted state before retrying; never execute a completed
      // operation again after an ambiguous network response.
      AgentDraft? remoteDraft;
      try {
        final latest = await AgentAssistantService.listDrafts(includeClosed: true);
        for (final candidate in latest) {
          if (candidate.draftId == draft.draftId) {
            remoteDraft = candidate;
            break;
          }
        }
      } catch (_) {}
      final current = remoteDraft ?? draft;
      if (current.status == 'executed') {
        if (!mounted) return;
        setState(() {
          _activeDrafts.removeWhere((d) => d.draftId == draft.draftId);
          unawaited(AgentAssistantService.cacheOfflineDrafts(_activeDrafts));
          _messages.add({'msg': 'This draft was already executed. No duplicate action was created.', 'isMe': false});
        });
        return;
      }
      if (current.status == 'cancelled' || current.status == 'expired') {
        if (!mounted) return;
        setState(() {
          _activeDrafts.removeWhere((d) => d.draftId == draft.draftId);
          unawaited(AgentAssistantService.cacheOfflineDrafts(_activeDrafts));
          _messages.add({'msg': 'This draft is no longer active. Create a new draft to continue.', 'isMe': false});
        });
        return;
      }
      if (current.status == 'executing') {
        if (!mounted) return;
        setState(() => _messages.add({'msg': 'This draft is already being processed. Refresh the conversation before retrying.', 'isMe': false}));
        return;
      }
      if (current.status != 'approved') {
        await AgentAssistantService.updateDraft(draftId: draft.draftId, values: values, items: items);
        final validated = await AgentAssistantService.validateDraft(draft.draftId);
        if (validated.status != 'ready' && validated.status != 'approved') {
          if (!mounted) return;
          setState(() {
            _upsertDraft(validated);
            _messages.add({'msg': 'Please resolve the draft validation issues before confirming it.', 'isMe': false});
          });
          return;
        }
        await AgentAssistantService.approveDraft(draft.draftId);
      }
      final execRes = await AgentAssistantService.executeDraft(
        draft.draftId,
        idempotencyKey: 'flutter-agent-draft-${draft.draftId}',
      );
      if (!mounted) return;
      final resultMap = execRes['result'] is Map
          ? Map<String, dynamic>.from(execRes['result'] as Map)
          : <String, dynamic>{};
      final message = (resultMap['message'] ?? execRes['message'] ?? '').toString().trim();
      setState(() {
        _activeDrafts.removeWhere((d) => d.draftId == draft.draftId);
        unawaited(AgentAssistantService.cacheOfflineDrafts(_activeDrafts));
        _messages.add({
          'msg': message.isNotEmpty ? message : 'Draft confirmed and executed successfully.',
          'isMe': false,
        });
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _messages.add({'msg': error.toString(), 'isMe': false}));
    } finally {
      if (mounted) setState(() => _busyDraftIds.remove(draft.draftId));
      _scrollToLatest();
    }
  }

  Future<void> _submitBillDraft(
    String customerName,
    String customerPhone,
    List<Map<String, dynamic>> items,
  ) async {
    final conversationId = (
      _activeBillDraft?['conversation_id'] ?? _conversationId ?? ''
    ).toString();
    if (conversationId.isEmpty || _billDraftBusy) return;

    setState(() => _billDraftBusy = true);
    try {
      final response = await AgentAssistantService.submitBillDraft(
        conversationId: conversationId,
        customerName: customerName,
        customerPhone: customerPhone,
        items: items,
      );
      final rawAction = response['action'];
      if (rawAction is! Map) {
        throw const AgentAssistantException(
          'The bill preview could not be prepared. Review the fields and try again.',
        );
      }
      final action = Map<String, dynamic>.from(rawAction);
      final actionId = action['action_id']?.toString() ?? '';
      if (actionId.isEmpty) {
        throw const AgentAssistantException(
          'The bill preview response was incomplete. Please try again.',
        );
      }
      if (!mounted) return;
      setState(() {
        _activeBillDraft = null;
        if (!_pendingActions.any((item) => item['action_id'] == actionId)) {
          _pendingActions.add(action);
        }
        _messages.add({
          'msg': 'Bill preview is ready. Review the details and tap Confirm to save.',
          'isMe': false,
        });
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _messages.add({'msg': error.toString(), 'isMe': false}));
    } finally {
      if (mounted) setState(() => _billDraftBusy = false);
      _scrollToLatest();
    }
  }

  Future<void> _cancelDraft(AgentDraft draft) async {
    if (draft.isOfflineOnly || draft.draftId.trim().isEmpty ||
        _busyDraftIds.contains(draft.draftId)) return;
    setState(() => _busyDraftIds.add(draft.draftId));
    try {
      await AgentAssistantService.cancelDraft(draft.draftId);
      if (!mounted) return;
      setState(() {
        _activeDrafts.removeWhere((d) => d.draftId == draft.draftId);
        unawaited(AgentAssistantService.cacheOfflineDrafts(_activeDrafts));
        _messages.add({
          'msg': 'Draft cancelled. No business data was changed.',
          'isMe': false,
        });
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _messages.add({'msg': error.toString(), 'isMe': false}));
    } finally {
      if (mounted) setState(() => _busyDraftIds.remove(draft.draftId));
      _scrollToLatest();
    }
  }

  Widget _buildPendingActionCard(Map<String, dynamic> action) {
    final actionId = action['action_id']?.toString() ?? '';
    final rawPreview = action['preview'];
    final preview = rawPreview is Map
        ? Map<String, dynamic>.from(rawPreview)
        : <String, dynamic>{};
    final operation = (preview['operation'] ??
            action['action_type'] ??
            'PENDING ACTION')
        .toString()
        .replaceAll('_', ' ');
    final isBusy = _busyActionIds.contains(actionId);
    final requiresWorkerPin =
        (preview['operation'] ?? action['action_type'] ?? '')
                .toString()
                .toUpperCase() ==
            'UPDATE_ATTENDANCE' ||
        action['action_type']?.toString().toUpperCase() == 'ATTENDANCE_RECORD';
    final attendancePinController = requiresWorkerPin
        ? _attendancePinControllers.putIfAbsent(
            actionId,
            TextEditingController.new,
          )
        : null;
    const visibleFields = [
      'invoice_number',
      'customer_name',
      'employee_name',
      'worker_id',
      'worker_name',
      'salary_monthly',
      'position',
      'assigned_work',
      'phone_last4',
      'product_name',
      'sku',
      'movement_type',
      'stock_before',
      'stock_after',
      'quantity',
      'unit',
      'reason',
      'attendance_date',
      'status_before',
      'status_after',
      'customer_phone_last4',
      'invoice_id',
      'order_id',
      'current_status',
      'resulting_status',
      'payment_method',
      'payment_status',
      'payment_amount',
      'total_amount',
      'amount',
      'balance_before',
      'balance_after',
      'outstanding_before',
      'outstanding_after',
    ];

    String displayValue(String key, dynamic value) {
      if (value is num &&
          (key.contains('amount') || key.startsWith('balance_') ||
              key.startsWith('outstanding_') || key == 'salary_monthly')) {
        return '₹' + value.toStringAsFixed(2);
      }
      if (key == 'customer_phone_last4' || key == 'phone_last4') {
        return '•••• ' + value.toString();
      }
      return value.toString();
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(38, 0, 8, 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFCBD5E1)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF172554).withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.fact_check_outlined, color: _primary, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  operation,
                  style: GoogleFonts.poppins(
                    color: _ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'REVIEW',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF9A3412),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final key in visibleFields)
            if (preview[key] != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(
                        key.replaceAll('_', ' '),
                        style: GoogleFonts.poppins(color: _muted, fontSize: 10),
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      child: Text(
                        displayValue(key, preview[key]),
                        textAlign: TextAlign.end,
                        style: GoogleFonts.poppins(
                          color: _ink,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          if (preview['items'] is List)
            for (final item in (preview['items'] as List).whereType<Map>())
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item['product_name'] ?? 'Item'} × ${item['quantity'] ?? ''}',
                      style: GoogleFonts.poppins(
                        color: _ink,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Selling price: ${displayValue('amount', item['unit_price'] ?? 0)} each  •  Line total: ${displayValue('amount', item['line_total'] ?? 0)}',
                      style: GoogleFonts.poppins(color: _ink, fontSize: 10),
                    ),
                    if (item['selling_price_override'] == true &&
                        item['catalog_unit_price'] != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Catalogue price: ${displayValue('amount', item['catalog_unit_price'])}  ·  Your price applies to this bill only',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF4338CA),
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (item['price_warning'] != null &&
                        item['price_warning'].toString().trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        item['price_warning'].toString(),
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF92400E),
                          fontSize: 9,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    if (item['stock_tracked'] == true &&
                        item['stock_before'] != null &&
                        item['stock_after_preview'] != null)
                      Text(
                        'Stock: ${item['stock_before']} → ${item['stock_after_preview']} after confirmation',
                        style: GoogleFonts.poppins(
                          color: _muted,
                          fontSize: 9,
                        ),
                      )
                    else
                      Text(
                        'Custom bill item · inventory will not change',
                        style: GoogleFonts.poppins(
                          color: _muted,
                          fontSize: 9,
                        ),
                      ),
                  ],
                ),
              ),
          if (preview['warning'] != null) ...[
            const SizedBox(height: 6),
            Text(
              preview['warning'].toString(),
              style: GoogleFonts.poppins(
                color: const Color(0xFF92400E),
                fontSize: 10,
                height: 1.45,
              ),
            ),
          ],
          if (requiresWorkerPin) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFC7D2FE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'WORKER PIN REQUIRED',
                    style: GoogleFonts.poppins(
                      color: _ink,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ask ${preview['employee_name'] ?? 'the worker'} to enter their 4-digit attendance PIN. The PIN is sent only for verification and is not saved in chat or the attendance preview.',
                    style: GoogleFonts.poppins(
                      color: _muted,
                      fontSize: 10,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 9),
                  TextField(
                    controller: attendancePinController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    maxLength: 4,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    onChanged: (_) {
                      if (mounted) setState(() {});
                    },
                    decoration: InputDecoration(
                      hintText: 'Enter 4-digit attendance PIN',
                      counterText: '',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isBusy ? null : () => _cancelPendingAction(action),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: FilledButton(
                  onPressed: isBusy ||
                          !_actionsEnabled ||
                          (requiresWorkerPin &&
                              attendancePinController?.text.trim().length != 4)
                      ? null
                      : () => _confirmPendingAction(
                            action,
                            workerPin: attendancePinController?.text,
                          ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                  ),
                  child: isBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Confirm'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'This is a saved draft preview. No invoice or stock change occurs until you confirm it.',
            style: GoogleFonts.poppins(color: _muted, fontSize: 9),
          ),
        ],
      ),
    );
  }

  bool get _showSuggestions =>
      !_messages.any((entry) => entry['isMe'] == true) && !_isSending;

  @override
  void dispose() {
    _recordingLimitTimer?.cancel();
    _speechCompleteSubscription?.cancel();
    _assistantAudioPlayer.dispose();
    _audioRecorder.dispose();
    _msgController.dispose();
    _scrollController.dispose();
    for (final controller in _attendancePinControllers.values) {
      controller.dispose();
    }
    _attendancePinControllers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        surfaceTintColor: Colors.white,
        elevation: 0,
        titleSpacing: 4,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.support_agent_rounded, color: _primary),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LiveTranslatedText(
                  'Help & Support',
                  style: GoogleFonts.poppins(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Retail Mind AI assistant',
                  style: GoogleFonts.poppins(color: _muted, fontSize: 10),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveTranslatedText(
                        'Ask Retail Mind',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Get app guidance or ask about your shop data.',
                        style: GoogleFonts.poppins(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Watch Retail Mind Tour',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RetailMindPromoPlayerPage(),
                    ),
                  ),
                  icon: const Icon(Icons.play_circle_outline_rounded, color: Colors.white, size: 22),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    shape: const CircleBorder(),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Agent Control Center',
                  onPressed: () async {
                    await Navigator.of(context).pushNamed('/agent-control-center');
                    if (mounted) _loadAgentCapabilities();
                  },
                  icon: const Icon(Icons.tune_rounded, color: Colors.white, size: 21),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    shape: const CircleBorder(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
              children: [
                if (!_agentEnabled) _buildAgentStatusBanner(),
                for (final message in _messages) _buildMessageBubble(message),
                if (_activeBillDraft != null)
                  AgentBillDraftCard(
                    draft: _activeBillDraft!,
                    isBusy: _billDraftBusy,
                    onSubmit: _submitBillDraft,
                    onDismiss: () => setState(() => _activeBillDraft = null),
                  ),
                for (final draft in _activeDrafts)
                  AgentDraftCard(
                    draft: draft,
                    isBusy: _busyDraftIds.contains(draft.draftId),
                    onSave: _saveDraft,
                    onValidate: _validateDraft,
                    onApproveAndExecute: _approveAndExecuteDraft,
                    onCancel: _cancelDraft,
                  ),
                for (final action in _pendingActions)
                  _buildPendingActionCard(action),
                if (_showSuggestions) _buildSuggestions(),
                if (_isSending) _buildTypingIndicator(),
              ],
            ),
          ),
          _buildComposer(),
        ],
      ),
    );
  }

  Widget _buildPromoCard(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const RetailMindPromoPlayerPage(),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 176,
                    child: Image.asset(
                      'assets/videos/retail_mind_promo_poster.jpg',
                      fit: BoxFit.cover,
                    ),
                  ),
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x22000000),
                            Color(0x00000000),
                            Color(0x66000000),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.20),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: _primary,
                      size: 36,
                    ),
                  ),
                  Positioned(
                    left: 14,
                    top: 13,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: LiveTranslatedText(
                        'RETAIL MIND',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 13, 15, 15),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LiveTranslatedText(
                            'See Retail Mind in action',
                            style: GoogleFonts.poppins(
                              color: _ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          LiveTranslatedText(
                            'A quick look at smarter shop management',
                            style: GoogleFonts.poppins(
                              color: _muted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    LiveTranslatedText(
                      '0:27',
                      style: GoogleFonts.poppins(
                        color: _primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAgentStatusBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: Color(0xFF92400E)),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              _isLoadingAgent
                  ? 'Checking Retail Mind Agent availability…'
                  : (_agentStatusMessage ?? 'The Retail Mind Agent is currently unavailable.'),
              style: GoogleFonts.poppins(
                color: const Color(0xFF78350F),
                fontSize: 10,
                height: 1.45,
              ),
            ),
          ),
          if (!_isLoadingAgent)
            IconButton(
              onPressed: _loadAgentCapabilities,
              tooltip: 'Retry connection',
              icon: const Icon(Icons.refresh_rounded, size: 18),
              color: const Color(0xFF92400E),
              visualDensity: VisualDensity.compact,
            ),
          if (!_isLoadingAgent)
            TextButton.icon(
              onPressed: () => Navigator.of(context).pushNamed('/agent-control-center'),
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: const Text('Manage'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF92400E),
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> message) {
    final isMe = message['isMe'] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe)
            Container(
              width: 30,
              height: 30,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: _primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.auto_awesome_rounded,
                  size: 17, color: _primary),
            ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.78,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                color: isMe ? _primary : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(17),
                  topRight: const Radius.circular(17),
                  bottomLeft: Radius.circular(isMe ? 17 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 17),
                ),
                border: isMe
                    ? null
                    : Border.all(color: const Color(0xFFE5EAF3)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF172554)
                        .withValues(alpha: isMe ? 0.08 : 0.035),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SelectableText(
                      message['msg'].toString(),
                      style: GoogleFonts.poppins(
                        color: isMe ? Colors.white : _ink,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ),
                  if (!isMe && _voiceEnabled)
                    IconButton(
                      tooltip: _speakingMessage == message['msg'].toString()
                          ? 'Playing assistant response'
                          : 'Speak this response',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      onPressed: () =>
                          _speakAgentMessage(message['msg'].toString()),
                      icon: Icon(
                        _speakingMessage == message['msg'].toString()
                            ? Icons.volume_up_rounded
                            : Icons.volume_down_rounded,
                        size: 17,
                        color: _primary,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestions() {
    return Padding(
      padding: const EdgeInsets.only(left: 38, top: 2, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LiveTranslatedText(
            'Try asking',
            style: GoogleFonts.poppins(
              color: _muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final suggestion in _suggestions)
                ActionChip(
                  label: Text(
                    suggestion,
                    style: GoogleFonts.poppins(
                      color: _primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFDDE3F0)),
                  onPressed: _isSending
                      ? null
                      : () => _sendMessage(suggestedMessage: suggestion),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(left: 38, bottom: 12),
      child: Row(
        children: [
          const SizedBox(
            width: 15,
            height: 15,
            child: CircularProgressIndicator(strokeWidth: 2, color: _primary),
          ),
          const SizedBox(width: 9),
          LiveTranslatedText(
            'Retail Mind is preparing an answer…',
            style: GoogleFonts.poppins(color: _muted, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: const Color(0xFFCBD5E1).withValues(alpha: 0.55)),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                enabled: _agentEnabled && !_isSending && !_isRecording,
                controller: _msgController,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                decoration: InputDecoration(
                  hintText: _agentEnabled
                      ? 'Ask Retail Mind to check or prepare an operation…'
                      : 'Agent unavailable on this backend',
                  hintStyle: GoogleFonts.poppins(color: _muted, fontSize: 11),
                  filled: true,
                  fillColor: const Color(0xFFF4F7FC),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(color: Color(0xFFE5EAF3)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(color: _primary, width: 1.3),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
            SizedBox(
              width: 43,
              height: 47,
              child: IconButton.filledTonal(
                onPressed: (_isSending || !_voiceEnabled)
                    ? null
                    : (_isRecording ? _stopAgentRecording : _startAgentRecording),
                tooltip: _isRecording
                    ? 'Stop voice recording'
                    : (_voiceEnabled
                        ? 'Record voice request'
                        : 'Enable Voice conversations in Agent Control Center'),
                style: IconButton.styleFrom(
                  foregroundColor: _isRecording ? Colors.white : _primary,
                  backgroundColor: _isRecording ? Colors.redAccent : const Color(0xFFEEF2FF),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  padding: EdgeInsets.zero,
                ),
                icon: Icon(
                  _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                  size: 19,
                ),
              ),
            ),
            const SizedBox(width: 7),
            SizedBox(
              width: 47,
              height: 47,
              child: FilledButton(
                onPressed: (_isSending || _isRecording || !_agentEnabled) ? null : _sendMessage,
                style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: const Icon(Icons.send_rounded, size: 19),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
