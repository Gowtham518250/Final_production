import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart' as audio;

import 'agent_assistant_service.dart';
import 'agent_draft_form_card.dart';
import 'editable_bill_draft_card.dart';
import 'ai_features_service.dart';
import 'language_provider.dart';
import 'live_translated_text.dart';
import 'retail_mind_promo_player_page.dart';
import 'widgets/live_ai_voice_indicator.dart';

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
    'Create bill: 2 kg rice at ₹50',
    'Show my sales & profit today',
    'Who owes Khata balance?',
    'Show low stock items',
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
  Map<String, dynamic>? _billDraft;
  Map<String, dynamic>? _formDraft;
  final Set<String> _busyActionIds = {};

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
          _messages.add({'msg': '🎙️ $transcript', 'isMe': true});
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
        // Show an editable form for a partly understood bill instead of
        // asking for each missing field in chat.
        _billDraft = response.pendingActions.isEmpty ? response.billDraft : null;
        _formDraft = response.pendingActions.isEmpty && response.billDraft == null
            ? response.draft
            : null;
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
        // Show an editable form for a partly understood bill instead of
        // asking for each missing field in chat.
        _billDraft = response.pendingActions.isEmpty ? response.billDraft : null;
        _formDraft = response.pendingActions.isEmpty && response.billDraft == null
            ? response.draft
            : null;
        _isSending = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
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

  Future<void> _submitBillDraft(Map<String, dynamic> fields) async {
    final action = await AgentAssistantService.submitBillDraft(
      conversationId: _conversationId ?? '',
      fields: fields,
    );
    if (!mounted) return;
    final actionId = action['action_id']?.toString() ?? '';
    setState(() {
      _billDraft = null;
      if (actionId.isNotEmpty &&
          !_pendingActions.any((item) => item['action_id'] == actionId)) {
        _pendingActions.add(action);
      }
      _messages.add({
        'msg': 'Bill preview is ready. Review it and tap confirm to save.',
        'isMe': false,
      });
    });
    _scrollToLatest();
  }

  Future<void> _submitFormDraft(
    String draftType,
    Map<String, dynamic> values,
  ) async {
    final action = await AgentAssistantService.submitDraft(
      conversationId: _conversationId ?? '',
      draftType: draftType,
      values: values,
    );
    if (!mounted) return;
    final actionId = action['action_id']?.toString() ?? '';
    setState(() {
      _formDraft = null;
      if (actionId.isNotEmpty &&
          !_pendingActions.any((item) => item['action_id'] == actionId)) {
        _pendingActions.add(action);
      }
      _messages.add({
        'msg': 'Preview is ready. Review it and tap confirm to save.',
        'isMe': false,
      });
    });
    _scrollToLatest();
  }

  Future<void> _confirmPendingAction(Map<String, dynamic> action) async {
    if (!_actionsEnabled) return;
    final actionId = action['action_id']?.toString() ?? '';
    final previewHash = action['preview_hash']?.toString() ?? '';
    if (actionId.isEmpty || previewHash.isEmpty ||
        _busyActionIds.contains(actionId)) {
      return;
    }

    final rawPreview = action['preview'];
    final preview = rawPreview is Map
        ? Map<String, dynamic>.from(rawPreview)
        : <String, dynamic>{};
    final actionType = (preview['operation'] ?? action['action_type'] ?? '')
        .toString()
        .toUpperCase();
    final requiresWorkerPin = actionType == 'CREATE_WORKER' ||
        preview['worker_pin_required'] == true;
    String? workerPin;
    if (requiresWorkerPin) {
      final pinController = TextEditingController();
      final enteredPin = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          var invalid = false;
          return StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: const Text('Set worker attendance PIN'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Enter a new 4-digit PIN for this worker. It is sent with confirmation and is never added to the chat.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pinController,
                    autofocus: true,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: '4-digit PIN',
                      errorText: invalid ? 'Enter exactly 4 digits.' : null,
                      counterText: '',
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) {
                      if (invalid) setDialogState(() => invalid = false);
                    },
                    onSubmitted: (value) {
                      final normalized = value.trim();
                      if (RegExp(r'^[0-9]{4}(Map<String, dynamic> action) async {
    final actionId = action['action_id']?.toString() ?? '';
    if (actionId.isEmpty || _busyActionIds.contains(actionId)) return;

    setState(() => _busyActionIds.add(actionId));
    try {
      await AgentAssistantService.cancelAction(actionId: actionId);
      if (!mounted) return;
      setState(() {
        _pendingActions.removeWhere((item) => item['action_id'] == actionId);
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

  Widget _buildPendingActionCard(Map<String, dynamic> action) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final innerBg = isDark ? const Color(0xFF1A243B) : const Color(0xFFF8FAFC);
    final border = isDark ? const Color(0xFF283552) : const Color(0xFFD5DEE9);
    final titleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;

    final actionId = action['action_id']?.toString() ?? '';
    final rawPreview = action['preview'];
    final preview = rawPreview is Map
        ? Map<String, dynamic>.from(rawPreview)
        : <String, dynamic>{};
    final rawOperation = (preview['operation'] ??
            action['action_type'] ??
            'PENDING ACTION')
        .toString()
        .toUpperCase();
    final operation = rawOperation.replaceAll('_', ' ');
    final isBill = rawOperation == 'CREATE_INVOICE';
    final requiresWorkerPin =
        rawOperation == 'CREATE_WORKER' || preview['worker_pin_required'] == true;
    final isBusy = _busyActionIds.contains(actionId);

    final (IconData opIcon, Color opColor) = () {
      if (isBill) {
        return (Icons.receipt_long_rounded, const Color(0xFF059669));
      }
      if (rawOperation.contains('KHATA') || rawOperation.contains('PAYMENT')) {
        return (Icons.account_balance_wallet_rounded, const Color(0xFF4F46E5));
      }
      if (rawOperation.contains('STOCK') || rawOperation.contains('INVENTORY')) {
        return (Icons.inventory_2_rounded, const Color(0xFFD97706));
      }
      if (rawOperation.contains('ATTENDANCE')) {
        return (Icons.badge_rounded, const Color(0xFF0284C7));
      }
      if (rawOperation.contains('ORDER')) {
        return (Icons.local_shipping_rounded, const Color(0xFF7C3AED));
      }
      return (Icons.fact_check_rounded, _primary);
    }();

    const visibleFields = [
      'invoice_number',
      'customer_name',
      'employee_name',
      'worker_id',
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
      'customer_phone',
      'invoice_id',
      'order_id',
      'current_status',
      'resulting_status',
      'payment_method',
      'payment_status',
      'payment_amount',
      'amount',
      'balance_before',
      'balance_after',
      'outstanding_before',
      'outstanding_after',
    ];

    const prettyLabels = {
      'invoice_number': 'Invoice #',
      'customer_name': 'Customer',
      'employee_name': 'Staff member',
      'worker_id': 'Worker ID',
      'product_name': 'Product',
      'sku': 'SKU / Barcode',
      'movement_type': 'Movement',
      'stock_before': 'Stock before',
      'stock_after': 'Stock after',
      'quantity': 'Quantity',
      'unit': 'Unit',
      'reason': 'Reason',
      'attendance_date': 'Date',
      'status_before': 'Current status',
      'status_after': 'New status',
      'customer_phone_last4': 'Phone',
      'customer_phone': 'Phone',
      'invoice_id': 'Invoice ID',
      'order_id': 'Order ID',
      'current_status': 'Current status',
      'resulting_status': 'New status',
      'payment_method': 'Payment mode',
      'payment_status': 'Payment status',
      'payment_amount': 'Payment amount',
      'amount': 'Amount',
      'balance_before': 'Previous balance',
      'balance_after': 'Updated balance',
      'outstanding_before': 'Due before',
      'outstanding_after': 'Due after',
    };

    String displayValue(String key, dynamic value) {
      if (value is num &&
          (key.contains('amount') ||
              key.startsWith('balance_') ||
              key.startsWith('outstanding_'))) {
        return '₹${value.toStringAsFixed(2)}';
      }
      if (key == 'customer_phone_last4') return '•••• $value';
      return value.toString();
    }

    final rawItems = preview['items'];
    final items = rawItems is List
        ? rawItems.whereType<Map>().toList()
        : const <Map>[];
    final totalAmount = preview['total_amount'];

    return Container(
      margin: const EdgeInsets.fromLTRB(38, 0, 8, 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF172554))
                .withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: opColor.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(opIcon, color: opColor, size: 18),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  isBill ? 'BILL PREVIEW' : operation,
                  style: GoogleFonts.poppins(
                    color: titleInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF451A03).withValues(alpha: 0.55)
                      : const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFFB45309).withValues(alpha: 0.45)
                        : const Color(0xFFFED7AA),
                  ),
                ),
                child: Text(
                  'REVIEW',
                  style: GoogleFonts.poppins(
                    color: isDark
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFF9A3412),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          for (final key in visibleFields)
            if (preview[key] != null && preview[key].toString().trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(
                        prettyLabels[key] ?? key.replaceAll('_', ' '),
                        style: GoogleFonts.poppins(color: subInk, fontSize: 11),
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      child: Text(
                        displayValue(key, preview[key]),
                        textAlign: TextAlign.end,
                        style: GoogleFonts.poppins(
                          color: titleInk,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: innerBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: Text(
                          'ITEM',
                          style: GoogleFonts.poppins(
                            color: subInk,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Text(
                          'QTY × RATE',
                          textAlign: TextAlign.right,
                          style: GoogleFonts.poppins(
                            color: subInk,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Text(
                          'TOTAL',
                          textAlign: TextAlign.right,
                          style: GoogleFonts.poppins(
                            color: subInk,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 12, color: border),
                  for (var idx = 0; idx < items.length; idx++) ...[
                    if (idx > 0) const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: Text(
                            (items[idx]['product_name'] ?? 'Item').toString(),
                            style: GoogleFonts.poppins(
                              color: titleInk,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Text(
                            '${items[idx]['quantity'] ?? ''}'
                            '${items[idx]['unit_price'] != null ? ' × ₹${items[idx]['unit_price']}' : ''}',
                            textAlign: TextAlign.right,
                            style: GoogleFonts.poppins(
                              color: subInk,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Text(
                            items[idx]['line_total'] == null
                                ? '—'
                                : '₹${(items[idx]['line_total'] is num ? (items[idx]['line_total'] as num).toStringAsFixed(2) : items[idx]['line_total'])}',
                            textAlign: TextAlign.right,
                            style: GoogleFonts.poppins(
                              color: titleInk,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (totalAmount != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: opColor.withValues(alpha: isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                children: [
                  Text(
                    'Total Bill Amount',
                    style: GoogleFonts.poppins(
                      color: titleInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    totalAmount is num
                        ? '₹${totalAmount.toStringAsFixed(2)}'
                        : '₹$totalAmount',
                    style: GoogleFonts.poppins(
                      color: opColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (preview['warning'] != null) ...[
            const SizedBox(height: 8),
            Text(
              preview['warning'].toString(),
              style: GoogleFonts.poppins(
                color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
                fontSize: 10.5,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (requiresWorkerPin)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 14, color: Color(0xFF0D9488)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'A new 4-digit attendance PIN is collected securely when you confirm this worker.',
                      style: GoogleFonts.poppins(color: subInk, fontSize: 9.5),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: OutlinedButton(
                  onPressed: isBusy ? null : () => _cancelPendingAction(action),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: subInk,
                    side: BorderSide(color: border),
                    minimumSize: const Size.fromHeight(44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                flex: requiresWorkerPin ? 7 : 6,
                child: FilledButton.icon(
                  onPressed: isBusy || !_actionsEnabled
                      ? null
                      : () => _confirmPendingAction(action),
                  style: FilledButton.styleFrom(
                    backgroundColor: opColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: isBusy
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded, size: 17),
                  label: Text(isBill ? 'Confirm & Save Bill' : 'Confirm'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _actionsEnabled
                ? 'Nothing is saved until you confirm this preview.'
                : 'Enable Assistant Actions in Agent Control Center to confirm.',
            style: GoogleFonts.poppins(color: subInk, fontSize: 9.5),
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF0B1020) : const Color(0xFFF4F7FC);
    final appBarBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final titleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: appBarBg,
        foregroundColor: titleInk,
        surfaceTintColor: appBarBg,
        elevation: 0,
        titleSpacing: 4,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _primary.withValues(alpha: isDark ? 0.22 : 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.support_agent_rounded,
                color: isDark ? const Color(0xFFA5B4FC) : _primary,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LiveTranslatedText(
                  'Help & Support',
                  style: GoogleFonts.poppins(
                    color: titleInk,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Retail Mind AI assistant',
                  style: GoogleFonts.poppins(color: subInk, fontSize: 10),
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
            margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F2447), Color(0xFF4338CA)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4338CA).withValues(alpha: 0.22),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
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
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Create bills, check profit, Khata or stock in 1 message.',
                            style: GoogleFonts.poppins(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Agent Control Center',
                      onPressed: () async {
                        await Navigator.of(context).pushNamed('/agent-control-center');
                        if (mounted) _loadAgentCapabilities();
                      },
                      icon: const Icon(Icons.tune_rounded, color: Colors.white, size: 20),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        shape: const CircleBorder(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _capabilityPill(
                      _agentEnabled ? 'Assistant On' : 'Checking',
                      _agentEnabled ? Icons.check_circle_rounded : Icons.hourglass_bottom_rounded,
                    ),
                    _capabilityPill(
                      _voiceEnabled ? 'Voice On' : 'Text Mode',
                      _voiceEnabled ? Icons.mic_rounded : Icons.keyboard_rounded,
                    ),
                    _capabilityPill(
                      _actionsEnabled ? '1-Step Bill Preview' : 'Read-Only',
                      _actionsEnabled ? Icons.bolt_rounded : Icons.visibility_rounded,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
              children: [
                _buildPromoCard(context),
                if (!_agentEnabled) _buildAgentStatusBanner(),
                for (final message in _messages) _buildMessageBubble(message),
                for (final action in _pendingActions)
                  _buildPendingActionCard(action),
                if (_formDraft != null && _actionsEnabled)
                  AgentDraftFormCard(
                    key: ObjectKey(_formDraft),
                    draft: _formDraft!,
                    onSave: _submitFormDraft,
                    onDismiss: () => setState(() => _formDraft = null),
                  ),
                if (_billDraft != null && _actionsEnabled)
                  EditableBillDraftCard(
                    key: ObjectKey(_billDraft),
                    draft: _billDraft!,
                    onSave: _submitBillDraft,
                    onDismiss: () => setState(() => _billDraft = null),
                  ),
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

  Widget _capabilityPill(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 12),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPromoCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final border = isDark ? const Color(0xFF23304A) : const Color(0xFFE2E8F0);
    final titleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const RetailMindPromoPlayerPage(),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 78,
                        height: 56,
                        child: Image.asset(
                          'assets/videos/retail_mind_promo_poster.jpg',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: _primary,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveTranslatedText(
                        'See Retail Mind in action',
                        style: GoogleFonts.poppins(
                          color: titleInk,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      LiveTranslatedText(
                        'A quick look at smarter shop management',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          color: subInk,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: _primary.withValues(alpha: isDark ? 0.22 : 0.10),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: LiveTranslatedText(
                    '0:27',
                    style: GoogleFonts.poppins(
                      color: isDark ? const Color(0xFFA5B4FC) : _primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAgentStatusBanner() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF451A03).withValues(alpha: 0.45)
            : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? const Color(0xFFB45309).withValues(alpha: 0.45)
              : const Color(0xFFFDE68A),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              _isLoadingAgent
                  ? 'Checking Retail Mind Agent availability…'
                  : (_agentStatusMessage ?? 'The Retail Mind Agent is currently unavailable.'),
              style: GoogleFonts.poppins(
                color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF78350F),
                fontSize: 10.5,
                height: 1.45,
              ),
            ),
          ),
          if (!_isLoadingAgent)
            IconButton(
              onPressed: _loadAgentCapabilities,
              tooltip: 'Retry connection',
              icon: const Icon(Icons.refresh_rounded, size: 18),
              color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
              visualDensity: VisualDensity.compact,
            ),
          if (!_isLoadingAgent)
            TextButton.icon(
              onPressed: () => Navigator.of(context).pushNamed('/agent-control-center'),
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: const Text('Manage'),
              style: TextButton.styleFrom(
                foregroundColor: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bubbleBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final bubbleBorder = isDark ? const Color(0xFF23304A) : const Color(0xFFE5EAF3);
    final bubbleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final accentTint = isDark ? const Color(0xFFA5B4FC) : _primary;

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
                color: _primary.withValues(alpha: isDark ? 0.22 : 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.auto_awesome_rounded,
                  size: 17, color: accentTint),
            ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.78,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                color: isMe ? _primary : bubbleBg,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(17),
                  topRight: const Radius.circular(17),
                  bottomLeft: Radius.circular(isMe ? 17 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 17),
                ),
                border: isMe ? null : Border.all(color: bubbleBorder),
                boxShadow: [
                  BoxShadow(
                    color: (isDark ? Colors.black : const Color(0xFF172554))
                        .withValues(alpha: isDark ? 0.20 : (isMe ? 0.08 : 0.035)),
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
                        color: isMe ? Colors.white : bubbleInk,
                        fontSize: 12.5,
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
                        color: accentTint,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;
    final chipBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final chipBorder = isDark ? const Color(0xFF283552) : const Color(0xFFDDE3F0);
    final chipInk = isDark ? const Color(0xFFA5B4FC) : _primary;

    return Padding(
      padding: const EdgeInsets.only(left: 38, top: 2, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LiveTranslatedText(
            'Try asking',
            style: GoogleFonts.poppins(
              color: subInk,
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
                  avatar: Icon(Icons.bolt_rounded, size: 14, color: chipInk),
                  label: Text(
                    suggestion,
                    style: GoogleFonts.poppins(
                      color: chipInk,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: chipBg,
                  side: BorderSide(color: chipBorder),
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
    return const Padding(
      padding: EdgeInsets.only(bottom: 12),
      child: LiveAiDetectionBanner(
        title: 'Retail Mind AI is detecting & analyzing…',
        subtitle: 'Preparing accurate answer or instant bill preview',
        isListening: false,
      ),
    );
  }

  Widget _buildComposer() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final fieldBg = isDark ? const Color(0xFF0B1020) : const Color(0xFFF4F7FC);
    final fieldBorder = isDark ? const Color(0xFF283552) : const Color(0xFFE5EAF3);
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;
    final inputInk = isDark ? const Color(0xFFF8FAFC) : _ink;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
        decoration: BoxDecoration(
          color: barBg,
          border: Border(
            top: BorderSide(
              color: (isDark ? const Color(0xFF23304A) : const Color(0xFFCBD5E1))
                  .withValues(alpha: 0.7),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isRecording)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: LiveAiDetectionBanner(
                  title: 'AI Listening live…',
                  subtitle:
                      'Speak items, customer, or question — tap Stop when done',
                  isListening: true,
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    enabled: _agentEnabled && !_isSending && !_isRecording,
                    controller: _msgController,
                    minLines: 1,
                    maxLines: 4,
                    style: GoogleFonts.poppins(color: inputInk, fontSize: 12.5),
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      hintText: _agentEnabled
                          ? 'Ask or say "bill 2 kg rice at 50"…'
                          : 'Agent unavailable on this backend',
                      hintStyle: GoogleFonts.poppins(color: subInk, fontSize: 11),
                      filled: true,
                      fillColor: fieldBg,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide(color: fieldBorder),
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
                  width: 46,
                  height: 47,
                  child: LiveAiPulseRing(
                    active: _isRecording,
                    ringColor: Colors.redAccent,
                    child: IconButton.filledTonal(
                      onPressed: (_isSending || !_voiceEnabled)
                          ? null
                          : (_isRecording
                                ? _stopAgentRecording
                                : _startAgentRecording),
                      tooltip: _isRecording
                          ? 'Stop voice recording'
                          : (_voiceEnabled
                                ? 'Record voice request'
                                : 'Enable Voice conversations in Agent Control Center'),
                      style: IconButton.styleFrom(
                        foregroundColor: _isRecording
                            ? Colors.white
                            : (isDark ? const Color(0xFFA5B4FC) : _primary),
                        backgroundColor: _isRecording
                            ? Colors.redAccent
                            : (isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFEEF2FF)),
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
                ),
                const SizedBox(width: 7),
                SizedBox(
                  width: 47,
                  height: 47,
                  child: FilledButton(
                    onPressed: (_isSending || _isRecording || !_agentEnabled)
                        ? null
                        : _sendMessage,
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
          ],
        ),
      ),
    );
  }
}
).hasMatch(normalized)) {
                        Navigator.of(dialogContext).pop(normalized);
                      } else {
                        setDialogState(() => invalid = true);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final normalized = pinController.text.trim();
                    if (RegExp(r'^[0-9]{4}(Map<String, dynamic> action) async {
    final actionId = action['action_id']?.toString() ?? '';
    if (actionId.isEmpty || _busyActionIds.contains(actionId)) return;

    setState(() => _busyActionIds.add(actionId));
    try {
      await AgentAssistantService.cancelAction(actionId: actionId);
      if (!mounted) return;
      setState(() {
        _pendingActions.removeWhere((item) => item['action_id'] == actionId);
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

  Widget _buildPendingActionCard(Map<String, dynamic> action) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final innerBg = isDark ? const Color(0xFF1A243B) : const Color(0xFFF8FAFC);
    final border = isDark ? const Color(0xFF283552) : const Color(0xFFD5DEE9);
    final titleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;

    final actionId = action['action_id']?.toString() ?? '';
    final rawPreview = action['preview'];
    final preview = rawPreview is Map
        ? Map<String, dynamic>.from(rawPreview)
        : <String, dynamic>{};
    final rawOperation = (preview['operation'] ??
            action['action_type'] ??
            'PENDING ACTION')
        .toString()
        .toUpperCase();
    final operation = rawOperation.replaceAll('_', ' ');
    final isBill = rawOperation == 'CREATE_INVOICE';
    final requiresWorkerPin =
        rawOperation == 'CREATE_WORKER' || preview['worker_pin_required'] == true;
    final isBusy = _busyActionIds.contains(actionId);

    final (IconData opIcon, Color opColor) = () {
      if (isBill) {
        return (Icons.receipt_long_rounded, const Color(0xFF059669));
      }
      if (rawOperation.contains('KHATA') || rawOperation.contains('PAYMENT')) {
        return (Icons.account_balance_wallet_rounded, const Color(0xFF4F46E5));
      }
      if (rawOperation.contains('STOCK') || rawOperation.contains('INVENTORY')) {
        return (Icons.inventory_2_rounded, const Color(0xFFD97706));
      }
      if (rawOperation.contains('ATTENDANCE')) {
        return (Icons.badge_rounded, const Color(0xFF0284C7));
      }
      if (rawOperation.contains('ORDER')) {
        return (Icons.local_shipping_rounded, const Color(0xFF7C3AED));
      }
      return (Icons.fact_check_rounded, _primary);
    }();

    const visibleFields = [
      'invoice_number',
      'customer_name',
      'employee_name',
      'worker_id',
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
      'customer_phone',
      'invoice_id',
      'order_id',
      'current_status',
      'resulting_status',
      'payment_method',
      'payment_status',
      'payment_amount',
      'amount',
      'balance_before',
      'balance_after',
      'outstanding_before',
      'outstanding_after',
    ];

    const prettyLabels = {
      'invoice_number': 'Invoice #',
      'customer_name': 'Customer',
      'employee_name': 'Staff member',
      'worker_id': 'Worker ID',
      'product_name': 'Product',
      'sku': 'SKU / Barcode',
      'movement_type': 'Movement',
      'stock_before': 'Stock before',
      'stock_after': 'Stock after',
      'quantity': 'Quantity',
      'unit': 'Unit',
      'reason': 'Reason',
      'attendance_date': 'Date',
      'status_before': 'Current status',
      'status_after': 'New status',
      'customer_phone_last4': 'Phone',
      'customer_phone': 'Phone',
      'invoice_id': 'Invoice ID',
      'order_id': 'Order ID',
      'current_status': 'Current status',
      'resulting_status': 'New status',
      'payment_method': 'Payment mode',
      'payment_status': 'Payment status',
      'payment_amount': 'Payment amount',
      'amount': 'Amount',
      'balance_before': 'Previous balance',
      'balance_after': 'Updated balance',
      'outstanding_before': 'Due before',
      'outstanding_after': 'Due after',
    };

    String displayValue(String key, dynamic value) {
      if (value is num &&
          (key.contains('amount') ||
              key.startsWith('balance_') ||
              key.startsWith('outstanding_'))) {
        return '₹${value.toStringAsFixed(2)}';
      }
      if (key == 'customer_phone_last4') return '•••• $value';
      return value.toString();
    }

    final rawItems = preview['items'];
    final items = rawItems is List
        ? rawItems.whereType<Map>().toList()
        : const <Map>[];
    final totalAmount = preview['total_amount'];

    return Container(
      margin: const EdgeInsets.fromLTRB(38, 0, 8, 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF172554))
                .withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: opColor.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(opIcon, color: opColor, size: 18),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  isBill ? 'BILL PREVIEW' : operation,
                  style: GoogleFonts.poppins(
                    color: titleInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF451A03).withValues(alpha: 0.55)
                      : const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFFB45309).withValues(alpha: 0.45)
                        : const Color(0xFFFED7AA),
                  ),
                ),
                child: Text(
                  'REVIEW',
                  style: GoogleFonts.poppins(
                    color: isDark
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFF9A3412),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          for (final key in visibleFields)
            if (preview[key] != null && preview[key].toString().trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(
                        prettyLabels[key] ?? key.replaceAll('_', ' '),
                        style: GoogleFonts.poppins(color: subInk, fontSize: 11),
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      child: Text(
                        displayValue(key, preview[key]),
                        textAlign: TextAlign.end,
                        style: GoogleFonts.poppins(
                          color: titleInk,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: innerBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: Text(
                          'ITEM',
                          style: GoogleFonts.poppins(
                            color: subInk,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Text(
                          'QTY × RATE',
                          textAlign: TextAlign.right,
                          style: GoogleFonts.poppins(
                            color: subInk,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Text(
                          'TOTAL',
                          textAlign: TextAlign.right,
                          style: GoogleFonts.poppins(
                            color: subInk,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 12, color: border),
                  for (var idx = 0; idx < items.length; idx++) ...[
                    if (idx > 0) const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: Text(
                            (items[idx]['product_name'] ?? 'Item').toString(),
                            style: GoogleFonts.poppins(
                              color: titleInk,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Text(
                            '${items[idx]['quantity'] ?? ''}'
                            '${items[idx]['unit_price'] != null ? ' × ₹${items[idx]['unit_price']}' : ''}',
                            textAlign: TextAlign.right,
                            style: GoogleFonts.poppins(
                              color: subInk,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Text(
                            items[idx]['line_total'] == null
                                ? '—'
                                : '₹${(items[idx]['line_total'] is num ? (items[idx]['line_total'] as num).toStringAsFixed(2) : items[idx]['line_total'])}',
                            textAlign: TextAlign.right,
                            style: GoogleFonts.poppins(
                              color: titleInk,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (totalAmount != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: opColor.withValues(alpha: isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                children: [
                  Text(
                    'Total Bill Amount',
                    style: GoogleFonts.poppins(
                      color: titleInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    totalAmount is num
                        ? '₹${totalAmount.toStringAsFixed(2)}'
                        : '₹$totalAmount',
                    style: GoogleFonts.poppins(
                      color: opColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (preview['warning'] != null) ...[
            const SizedBox(height: 8),
            Text(
              preview['warning'].toString(),
              style: GoogleFonts.poppins(
                color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
                fontSize: 10.5,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (requiresWorkerPin)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 14, color: Color(0xFF0D9488)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'A new 4-digit attendance PIN is collected securely when you confirm this worker.',
                      style: GoogleFonts.poppins(color: subInk, fontSize: 9.5),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: OutlinedButton(
                  onPressed: isBusy ? null : () => _cancelPendingAction(action),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: subInk,
                    side: BorderSide(color: border),
                    minimumSize: const Size.fromHeight(44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                flex: requiresWorkerPin ? 7 : 6,
                child: FilledButton.icon(
                  onPressed: isBusy || !_actionsEnabled
                      ? null
                      : () => _confirmPendingAction(action),
                  style: FilledButton.styleFrom(
                    backgroundColor: opColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: isBusy
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded, size: 17),
                  label: Text(isBill ? 'Confirm & Save Bill' : 'Confirm'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _actionsEnabled
                ? 'Nothing is saved until you confirm this preview.'
                : 'Enable Assistant Actions in Agent Control Center to confirm.',
            style: GoogleFonts.poppins(color: subInk, fontSize: 9.5),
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF0B1020) : const Color(0xFFF4F7FC);
    final appBarBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final titleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: appBarBg,
        foregroundColor: titleInk,
        surfaceTintColor: appBarBg,
        elevation: 0,
        titleSpacing: 4,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _primary.withValues(alpha: isDark ? 0.22 : 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.support_agent_rounded,
                color: isDark ? const Color(0xFFA5B4FC) : _primary,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LiveTranslatedText(
                  'Help & Support',
                  style: GoogleFonts.poppins(
                    color: titleInk,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Retail Mind AI assistant',
                  style: GoogleFonts.poppins(color: subInk, fontSize: 10),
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
            margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F2447), Color(0xFF4338CA)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4338CA).withValues(alpha: 0.22),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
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
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Create bills, check profit, Khata or stock in 1 message.',
                            style: GoogleFonts.poppins(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Agent Control Center',
                      onPressed: () async {
                        await Navigator.of(context).pushNamed('/agent-control-center');
                        if (mounted) _loadAgentCapabilities();
                      },
                      icon: const Icon(Icons.tune_rounded, color: Colors.white, size: 20),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        shape: const CircleBorder(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _capabilityPill(
                      _agentEnabled ? 'Assistant On' : 'Checking',
                      _agentEnabled ? Icons.check_circle_rounded : Icons.hourglass_bottom_rounded,
                    ),
                    _capabilityPill(
                      _voiceEnabled ? 'Voice On' : 'Text Mode',
                      _voiceEnabled ? Icons.mic_rounded : Icons.keyboard_rounded,
                    ),
                    _capabilityPill(
                      _actionsEnabled ? '1-Step Bill Preview' : 'Read-Only',
                      _actionsEnabled ? Icons.bolt_rounded : Icons.visibility_rounded,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
              children: [
                _buildPromoCard(context),
                if (!_agentEnabled) _buildAgentStatusBanner(),
                for (final message in _messages) _buildMessageBubble(message),
                for (final action in _pendingActions)
                  _buildPendingActionCard(action),
                if (_formDraft != null && _actionsEnabled)
                  AgentDraftFormCard(
                    key: ObjectKey(_formDraft),
                    draft: _formDraft!,
                    onSave: _submitFormDraft,
                    onDismiss: () => setState(() => _formDraft = null),
                  ),
                if (_billDraft != null && _actionsEnabled)
                  EditableBillDraftCard(
                    key: ObjectKey(_billDraft),
                    draft: _billDraft!,
                    onSave: _submitBillDraft,
                    onDismiss: () => setState(() => _billDraft = null),
                  ),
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

  Widget _capabilityPill(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 12),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPromoCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final border = isDark ? const Color(0xFF23304A) : const Color(0xFFE2E8F0);
    final titleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const RetailMindPromoPlayerPage(),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 78,
                        height: 56,
                        child: Image.asset(
                          'assets/videos/retail_mind_promo_poster.jpg',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: _primary,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveTranslatedText(
                        'See Retail Mind in action',
                        style: GoogleFonts.poppins(
                          color: titleInk,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      LiveTranslatedText(
                        'A quick look at smarter shop management',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          color: subInk,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: _primary.withValues(alpha: isDark ? 0.22 : 0.10),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: LiveTranslatedText(
                    '0:27',
                    style: GoogleFonts.poppins(
                      color: isDark ? const Color(0xFFA5B4FC) : _primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAgentStatusBanner() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF451A03).withValues(alpha: 0.45)
            : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? const Color(0xFFB45309).withValues(alpha: 0.45)
              : const Color(0xFFFDE68A),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              _isLoadingAgent
                  ? 'Checking Retail Mind Agent availability…'
                  : (_agentStatusMessage ?? 'The Retail Mind Agent is currently unavailable.'),
              style: GoogleFonts.poppins(
                color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF78350F),
                fontSize: 10.5,
                height: 1.45,
              ),
            ),
          ),
          if (!_isLoadingAgent)
            IconButton(
              onPressed: _loadAgentCapabilities,
              tooltip: 'Retry connection',
              icon: const Icon(Icons.refresh_rounded, size: 18),
              color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
              visualDensity: VisualDensity.compact,
            ),
          if (!_isLoadingAgent)
            TextButton.icon(
              onPressed: () => Navigator.of(context).pushNamed('/agent-control-center'),
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: const Text('Manage'),
              style: TextButton.styleFrom(
                foregroundColor: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bubbleBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final bubbleBorder = isDark ? const Color(0xFF23304A) : const Color(0xFFE5EAF3);
    final bubbleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final accentTint = isDark ? const Color(0xFFA5B4FC) : _primary;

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
                color: _primary.withValues(alpha: isDark ? 0.22 : 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.auto_awesome_rounded,
                  size: 17, color: accentTint),
            ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.78,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                color: isMe ? _primary : bubbleBg,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(17),
                  topRight: const Radius.circular(17),
                  bottomLeft: Radius.circular(isMe ? 17 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 17),
                ),
                border: isMe ? null : Border.all(color: bubbleBorder),
                boxShadow: [
                  BoxShadow(
                    color: (isDark ? Colors.black : const Color(0xFF172554))
                        .withValues(alpha: isDark ? 0.20 : (isMe ? 0.08 : 0.035)),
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
                        color: isMe ? Colors.white : bubbleInk,
                        fontSize: 12.5,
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
                        color: accentTint,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;
    final chipBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final chipBorder = isDark ? const Color(0xFF283552) : const Color(0xFFDDE3F0);
    final chipInk = isDark ? const Color(0xFFA5B4FC) : _primary;

    return Padding(
      padding: const EdgeInsets.only(left: 38, top: 2, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LiveTranslatedText(
            'Try asking',
            style: GoogleFonts.poppins(
              color: subInk,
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
                  avatar: Icon(Icons.bolt_rounded, size: 14, color: chipInk),
                  label: Text(
                    suggestion,
                    style: GoogleFonts.poppins(
                      color: chipInk,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: chipBg,
                  side: BorderSide(color: chipBorder),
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
    return const Padding(
      padding: EdgeInsets.only(bottom: 12),
      child: LiveAiDetectionBanner(
        title: 'Retail Mind AI is detecting & analyzing…',
        subtitle: 'Preparing accurate answer or instant bill preview',
        isListening: false,
      ),
    );
  }

  Widget _buildComposer() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final fieldBg = isDark ? const Color(0xFF0B1020) : const Color(0xFFF4F7FC);
    final fieldBorder = isDark ? const Color(0xFF283552) : const Color(0xFFE5EAF3);
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;
    final inputInk = isDark ? const Color(0xFFF8FAFC) : _ink;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
        decoration: BoxDecoration(
          color: barBg,
          border: Border(
            top: BorderSide(
              color: (isDark ? const Color(0xFF23304A) : const Color(0xFFCBD5E1))
                  .withValues(alpha: 0.7),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isRecording)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: LiveAiDetectionBanner(
                  title: 'AI Listening live…',
                  subtitle:
                      'Speak items, customer, or question — tap Stop when done',
                  isListening: true,
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    enabled: _agentEnabled && !_isSending && !_isRecording,
                    controller: _msgController,
                    minLines: 1,
                    maxLines: 4,
                    style: GoogleFonts.poppins(color: inputInk, fontSize: 12.5),
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      hintText: _agentEnabled
                          ? 'Ask or say "bill 2 kg rice at 50"…'
                          : 'Agent unavailable on this backend',
                      hintStyle: GoogleFonts.poppins(color: subInk, fontSize: 11),
                      filled: true,
                      fillColor: fieldBg,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide(color: fieldBorder),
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
                  width: 46,
                  height: 47,
                  child: LiveAiPulseRing(
                    active: _isRecording,
                    ringColor: Colors.redAccent,
                    child: IconButton.filledTonal(
                      onPressed: (_isSending || !_voiceEnabled)
                          ? null
                          : (_isRecording
                                ? _stopAgentRecording
                                : _startAgentRecording),
                      tooltip: _isRecording
                          ? 'Stop voice recording'
                          : (_voiceEnabled
                                ? 'Record voice request'
                                : 'Enable Voice conversations in Agent Control Center'),
                      style: IconButton.styleFrom(
                        foregroundColor: _isRecording
                            ? Colors.white
                            : (isDark ? const Color(0xFFA5B4FC) : _primary),
                        backgroundColor: _isRecording
                            ? Colors.redAccent
                            : (isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFEEF2FF)),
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
                ),
                const SizedBox(width: 7),
                SizedBox(
                  width: 47,
                  height: 47,
                  child: FilledButton(
                    onPressed: (_isSending || _isRecording || !_agentEnabled)
                        ? null
                        : _sendMessage,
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
          ],
        ),
      ),
    );
  }
}
).hasMatch(normalized)) {
                      Navigator.of(dialogContext).pop(normalized);
                    } else {
                      setDialogState(() => invalid = true);
                    }
                  },
                  child: const Text('Continue'),
                ),
              ],
            ),
          );
        },
      );
      pinController.dispose();
      if (enteredPin == null) return;
      workerPin = enteredPin;
    }

    setState(() => _busyActionIds.add(actionId));
    try {
      final result = await AgentAssistantService.confirmAction(
        actionId: actionId,
        previewHash: previewHash,
        workerPin: workerPin,
      );
      if (!mounted) return;
      setState(() {
        _pendingActions.removeWhere((item) => item['action_id'] == actionId);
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

  Widget _buildPendingActionCard(Map<String, dynamic> action) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final innerBg = isDark ? const Color(0xFF1A243B) : const Color(0xFFF8FAFC);
    final border = isDark ? const Color(0xFF283552) : const Color(0xFFD5DEE9);
    final titleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;

    final actionId = action['action_id']?.toString() ?? '';
    final rawPreview = action['preview'];
    final preview = rawPreview is Map
        ? Map<String, dynamic>.from(rawPreview)
        : <String, dynamic>{};
    final rawOperation = (preview['operation'] ??
            action['action_type'] ??
            'PENDING ACTION')
        .toString()
        .toUpperCase();
    final operation = rawOperation.replaceAll('_', ' ');
    final isBill = rawOperation == 'CREATE_INVOICE';
    final requiresWorkerPin =
        rawOperation == 'CREATE_WORKER' || preview['worker_pin_required'] == true;
    final isBusy = _busyActionIds.contains(actionId);

    final (IconData opIcon, Color opColor) = () {
      if (isBill) {
        return (Icons.receipt_long_rounded, const Color(0xFF059669));
      }
      if (rawOperation.contains('KHATA') || rawOperation.contains('PAYMENT')) {
        return (Icons.account_balance_wallet_rounded, const Color(0xFF4F46E5));
      }
      if (rawOperation.contains('STOCK') || rawOperation.contains('INVENTORY')) {
        return (Icons.inventory_2_rounded, const Color(0xFFD97706));
      }
      if (rawOperation.contains('ATTENDANCE')) {
        return (Icons.badge_rounded, const Color(0xFF0284C7));
      }
      if (rawOperation.contains('ORDER')) {
        return (Icons.local_shipping_rounded, const Color(0xFF7C3AED));
      }
      return (Icons.fact_check_rounded, _primary);
    }();

    const visibleFields = [
      'invoice_number',
      'customer_name',
      'employee_name',
      'worker_id',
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
      'customer_phone',
      'invoice_id',
      'order_id',
      'current_status',
      'resulting_status',
      'payment_method',
      'payment_status',
      'payment_amount',
      'amount',
      'balance_before',
      'balance_after',
      'outstanding_before',
      'outstanding_after',
    ];

    const prettyLabels = {
      'invoice_number': 'Invoice #',
      'customer_name': 'Customer',
      'employee_name': 'Staff member',
      'worker_id': 'Worker ID',
      'product_name': 'Product',
      'sku': 'SKU / Barcode',
      'movement_type': 'Movement',
      'stock_before': 'Stock before',
      'stock_after': 'Stock after',
      'quantity': 'Quantity',
      'unit': 'Unit',
      'reason': 'Reason',
      'attendance_date': 'Date',
      'status_before': 'Current status',
      'status_after': 'New status',
      'customer_phone_last4': 'Phone',
      'customer_phone': 'Phone',
      'invoice_id': 'Invoice ID',
      'order_id': 'Order ID',
      'current_status': 'Current status',
      'resulting_status': 'New status',
      'payment_method': 'Payment mode',
      'payment_status': 'Payment status',
      'payment_amount': 'Payment amount',
      'amount': 'Amount',
      'balance_before': 'Previous balance',
      'balance_after': 'Updated balance',
      'outstanding_before': 'Due before',
      'outstanding_after': 'Due after',
    };

    String displayValue(String key, dynamic value) {
      if (value is num &&
          (key.contains('amount') ||
              key.startsWith('balance_') ||
              key.startsWith('outstanding_'))) {
        return '₹${value.toStringAsFixed(2)}';
      }
      if (key == 'customer_phone_last4') return '•••• $value';
      return value.toString();
    }

    final rawItems = preview['items'];
    final items = rawItems is List
        ? rawItems.whereType<Map>().toList()
        : const <Map>[];
    final totalAmount = preview['total_amount'];

    return Container(
      margin: const EdgeInsets.fromLTRB(38, 0, 8, 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF172554))
                .withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: opColor.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(opIcon, color: opColor, size: 18),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  isBill ? 'BILL PREVIEW' : operation,
                  style: GoogleFonts.poppins(
                    color: titleInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF451A03).withValues(alpha: 0.55)
                      : const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFFB45309).withValues(alpha: 0.45)
                        : const Color(0xFFFED7AA),
                  ),
                ),
                child: Text(
                  'REVIEW',
                  style: GoogleFonts.poppins(
                    color: isDark
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFF9A3412),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          for (final key in visibleFields)
            if (preview[key] != null && preview[key].toString().trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(
                        prettyLabels[key] ?? key.replaceAll('_', ' '),
                        style: GoogleFonts.poppins(color: subInk, fontSize: 11),
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      child: Text(
                        displayValue(key, preview[key]),
                        textAlign: TextAlign.end,
                        style: GoogleFonts.poppins(
                          color: titleInk,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: innerBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: Text(
                          'ITEM',
                          style: GoogleFonts.poppins(
                            color: subInk,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Text(
                          'QTY × RATE',
                          textAlign: TextAlign.right,
                          style: GoogleFonts.poppins(
                            color: subInk,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Text(
                          'TOTAL',
                          textAlign: TextAlign.right,
                          style: GoogleFonts.poppins(
                            color: subInk,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 12, color: border),
                  for (var idx = 0; idx < items.length; idx++) ...[
                    if (idx > 0) const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: Text(
                            (items[idx]['product_name'] ?? 'Item').toString(),
                            style: GoogleFonts.poppins(
                              color: titleInk,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Text(
                            '${items[idx]['quantity'] ?? ''}'
                            '${items[idx]['unit_price'] != null ? ' × ₹${items[idx]['unit_price']}' : ''}',
                            textAlign: TextAlign.right,
                            style: GoogleFonts.poppins(
                              color: subInk,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Text(
                            items[idx]['line_total'] == null
                                ? '—'
                                : '₹${(items[idx]['line_total'] is num ? (items[idx]['line_total'] as num).toStringAsFixed(2) : items[idx]['line_total'])}',
                            textAlign: TextAlign.right,
                            style: GoogleFonts.poppins(
                              color: titleInk,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (totalAmount != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: opColor.withValues(alpha: isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                children: [
                  Text(
                    'Total Bill Amount',
                    style: GoogleFonts.poppins(
                      color: titleInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    totalAmount is num
                        ? '₹${totalAmount.toStringAsFixed(2)}'
                        : '₹$totalAmount',
                    style: GoogleFonts.poppins(
                      color: opColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (preview['warning'] != null) ...[
            const SizedBox(height: 8),
            Text(
              preview['warning'].toString(),
              style: GoogleFonts.poppins(
                color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
                fontSize: 10.5,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (requiresWorkerPin)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 14, color: Color(0xFF0D9488)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'A new 4-digit attendance PIN is collected securely when you confirm this worker.',
                      style: GoogleFonts.poppins(color: subInk, fontSize: 9.5),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: OutlinedButton(
                  onPressed: isBusy ? null : () => _cancelPendingAction(action),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: subInk,
                    side: BorderSide(color: border),
                    minimumSize: const Size.fromHeight(44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                flex: requiresWorkerPin ? 7 : 6,
                child: FilledButton.icon(
                  onPressed: isBusy || !_actionsEnabled
                      ? null
                      : () => _confirmPendingAction(action),
                  style: FilledButton.styleFrom(
                    backgroundColor: opColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: isBusy
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded, size: 17),
                  label: Text(isBill ? 'Confirm & Save Bill' : 'Confirm'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _actionsEnabled
                ? 'Nothing is saved until you confirm this preview.'
                : 'Enable Assistant Actions in Agent Control Center to confirm.',
            style: GoogleFonts.poppins(color: subInk, fontSize: 9.5),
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF0B1020) : const Color(0xFFF4F7FC);
    final appBarBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final titleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: appBarBg,
        foregroundColor: titleInk,
        surfaceTintColor: appBarBg,
        elevation: 0,
        titleSpacing: 4,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _primary.withValues(alpha: isDark ? 0.22 : 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.support_agent_rounded,
                color: isDark ? const Color(0xFFA5B4FC) : _primary,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LiveTranslatedText(
                  'Help & Support',
                  style: GoogleFonts.poppins(
                    color: titleInk,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Retail Mind AI assistant',
                  style: GoogleFonts.poppins(color: subInk, fontSize: 10),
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
            margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F2447), Color(0xFF4338CA)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4338CA).withValues(alpha: 0.22),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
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
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Create bills, check profit, Khata or stock in 1 message.',
                            style: GoogleFonts.poppins(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Agent Control Center',
                      onPressed: () async {
                        await Navigator.of(context).pushNamed('/agent-control-center');
                        if (mounted) _loadAgentCapabilities();
                      },
                      icon: const Icon(Icons.tune_rounded, color: Colors.white, size: 20),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        shape: const CircleBorder(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _capabilityPill(
                      _agentEnabled ? 'Assistant On' : 'Checking',
                      _agentEnabled ? Icons.check_circle_rounded : Icons.hourglass_bottom_rounded,
                    ),
                    _capabilityPill(
                      _voiceEnabled ? 'Voice On' : 'Text Mode',
                      _voiceEnabled ? Icons.mic_rounded : Icons.keyboard_rounded,
                    ),
                    _capabilityPill(
                      _actionsEnabled ? '1-Step Bill Preview' : 'Read-Only',
                      _actionsEnabled ? Icons.bolt_rounded : Icons.visibility_rounded,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
              children: [
                _buildPromoCard(context),
                if (!_agentEnabled) _buildAgentStatusBanner(),
                for (final message in _messages) _buildMessageBubble(message),
                for (final action in _pendingActions)
                  _buildPendingActionCard(action),
                if (_formDraft != null && _actionsEnabled)
                  AgentDraftFormCard(
                    key: ObjectKey(_formDraft),
                    draft: _formDraft!,
                    onSave: _submitFormDraft,
                    onDismiss: () => setState(() => _formDraft = null),
                  ),
                if (_billDraft != null && _actionsEnabled)
                  EditableBillDraftCard(
                    key: ObjectKey(_billDraft),
                    draft: _billDraft!,
                    onSave: _submitBillDraft,
                    onDismiss: () => setState(() => _billDraft = null),
                  ),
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

  Widget _capabilityPill(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 12),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPromoCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final border = isDark ? const Color(0xFF23304A) : const Color(0xFFE2E8F0);
    final titleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const RetailMindPromoPlayerPage(),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 78,
                        height: 56,
                        child: Image.asset(
                          'assets/videos/retail_mind_promo_poster.jpg',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: _primary,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveTranslatedText(
                        'See Retail Mind in action',
                        style: GoogleFonts.poppins(
                          color: titleInk,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      LiveTranslatedText(
                        'A quick look at smarter shop management',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          color: subInk,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: _primary.withValues(alpha: isDark ? 0.22 : 0.10),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: LiveTranslatedText(
                    '0:27',
                    style: GoogleFonts.poppins(
                      color: isDark ? const Color(0xFFA5B4FC) : _primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAgentStatusBanner() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF451A03).withValues(alpha: 0.45)
            : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? const Color(0xFFB45309).withValues(alpha: 0.45)
              : const Color(0xFFFDE68A),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              _isLoadingAgent
                  ? 'Checking Retail Mind Agent availability…'
                  : (_agentStatusMessage ?? 'The Retail Mind Agent is currently unavailable.'),
              style: GoogleFonts.poppins(
                color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF78350F),
                fontSize: 10.5,
                height: 1.45,
              ),
            ),
          ),
          if (!_isLoadingAgent)
            IconButton(
              onPressed: _loadAgentCapabilities,
              tooltip: 'Retry connection',
              icon: const Icon(Icons.refresh_rounded, size: 18),
              color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
              visualDensity: VisualDensity.compact,
            ),
          if (!_isLoadingAgent)
            TextButton.icon(
              onPressed: () => Navigator.of(context).pushNamed('/agent-control-center'),
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: const Text('Manage'),
              style: TextButton.styleFrom(
                foregroundColor: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bubbleBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final bubbleBorder = isDark ? const Color(0xFF23304A) : const Color(0xFFE5EAF3);
    final bubbleInk = isDark ? const Color(0xFFF8FAFC) : _ink;
    final accentTint = isDark ? const Color(0xFFA5B4FC) : _primary;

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
                color: _primary.withValues(alpha: isDark ? 0.22 : 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.auto_awesome_rounded,
                  size: 17, color: accentTint),
            ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.78,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                color: isMe ? _primary : bubbleBg,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(17),
                  topRight: const Radius.circular(17),
                  bottomLeft: Radius.circular(isMe ? 17 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 17),
                ),
                border: isMe ? null : Border.all(color: bubbleBorder),
                boxShadow: [
                  BoxShadow(
                    color: (isDark ? Colors.black : const Color(0xFF172554))
                        .withValues(alpha: isDark ? 0.20 : (isMe ? 0.08 : 0.035)),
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
                        color: isMe ? Colors.white : bubbleInk,
                        fontSize: 12.5,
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
                        color: accentTint,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;
    final chipBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final chipBorder = isDark ? const Color(0xFF283552) : const Color(0xFFDDE3F0);
    final chipInk = isDark ? const Color(0xFFA5B4FC) : _primary;

    return Padding(
      padding: const EdgeInsets.only(left: 38, top: 2, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LiveTranslatedText(
            'Try asking',
            style: GoogleFonts.poppins(
              color: subInk,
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
                  avatar: Icon(Icons.bolt_rounded, size: 14, color: chipInk),
                  label: Text(
                    suggestion,
                    style: GoogleFonts.poppins(
                      color: chipInk,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: chipBg,
                  side: BorderSide(color: chipBorder),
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
    return const Padding(
      padding: EdgeInsets.only(bottom: 12),
      child: LiveAiDetectionBanner(
        title: 'Retail Mind AI is detecting & analyzing…',
        subtitle: 'Preparing accurate answer or instant bill preview',
        isListening: false,
      ),
    );
  }

  Widget _buildComposer() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barBg = isDark ? const Color(0xFF121A2B) : Colors.white;
    final fieldBg = isDark ? const Color(0xFF0B1020) : const Color(0xFFF4F7FC);
    final fieldBorder = isDark ? const Color(0xFF283552) : const Color(0xFFE5EAF3);
    final subInk = isDark ? const Color(0xFF94A3B8) : _muted;
    final inputInk = isDark ? const Color(0xFFF8FAFC) : _ink;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
        decoration: BoxDecoration(
          color: barBg,
          border: Border(
            top: BorderSide(
              color: (isDark ? const Color(0xFF23304A) : const Color(0xFFCBD5E1))
                  .withValues(alpha: 0.7),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isRecording)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: LiveAiDetectionBanner(
                  title: 'AI Listening live…',
                  subtitle:
                      'Speak items, customer, or question — tap Stop when done',
                  isListening: true,
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    enabled: _agentEnabled && !_isSending && !_isRecording,
                    controller: _msgController,
                    minLines: 1,
                    maxLines: 4,
                    style: GoogleFonts.poppins(color: inputInk, fontSize: 12.5),
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      hintText: _agentEnabled
                          ? 'Ask or say "bill 2 kg rice at 50"…'
                          : 'Agent unavailable on this backend',
                      hintStyle: GoogleFonts.poppins(color: subInk, fontSize: 11),
                      filled: true,
                      fillColor: fieldBg,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide(color: fieldBorder),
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
                  width: 46,
                  height: 47,
                  child: LiveAiPulseRing(
                    active: _isRecording,
                    ringColor: Colors.redAccent,
                    child: IconButton.filledTonal(
                      onPressed: (_isSending || !_voiceEnabled)
                          ? null
                          : (_isRecording
                                ? _stopAgentRecording
                                : _startAgentRecording),
                      tooltip: _isRecording
                          ? 'Stop voice recording'
                          : (_voiceEnabled
                                ? 'Record voice request'
                                : 'Enable Voice conversations in Agent Control Center'),
                      style: IconButton.styleFrom(
                        foregroundColor: _isRecording
                            ? Colors.white
                            : (isDark ? const Color(0xFFA5B4FC) : _primary),
                        backgroundColor: _isRecording
                            ? Colors.redAccent
                            : (isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFEEF2FF)),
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
                ),
                const SizedBox(width: 7),
                SizedBox(
                  width: 47,
                  height: 47,
                  child: FilledButton(
                    onPressed: (_isSending || _isRecording || !_agentEnabled)
                        ? null
                        : _sendMessage,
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
          ],
        ),
      ),
    );
  }
}
