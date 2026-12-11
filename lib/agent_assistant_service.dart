import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;

import 'package:http/http.dart' as http;


import 'api_client.dart';
import 'models/agent_draft.dart';
import 'secure_token_storage.dart';

class AgentAssistantException implements Exception {
  final String message;
  final int? statusCode;
  final String? conversationId;

  const AgentAssistantException(
    this.message, {
    this.statusCode,
    this.conversationId,
  });

  @override
  String toString() => message;
}

class AgentChatResponse {
  final String conversationId;
  final String answer;
  final List<Map<String, dynamic>> pendingActions;
  final String? transcript;
  final Map<String, dynamic>? draft;
  final Map<String, dynamic>? billDraft;

  const AgentChatResponse({
    required this.conversationId,
    required this.answer,
    required this.pendingActions,
    this.transcript,
    this.draft,
    this.billDraft,
  });
}

/// Authenticated client for the backend's owner-only Agent API.
///
/// The model never receives a client-supplied shop ID. The backend resolves
/// the tenant from the owner's access token. Financial/business writes are
/// represented as previews and can only be confirmed through this API.
class AgentAssistantService {
  static const String _base = '/api/agent';
  static const String capabilitiesPath = '$_base/capabilities';

  static Map<String, dynamic> _decodeMap(http.Response response) {
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }
    return decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : <String, dynamic>{};
  }

  static Never _throwResponseError(http.Response response) {
    final payload = _decodeMap(response);
    final rawDetail = payload['detail'] ?? payload['message'] ?? payload['error'];
    final detailMap = rawDetail is Map
        ? Map<String, dynamic>.from(rawDetail)
        : <String, dynamic>{};
    final conversationId = (
      payload['conversation_id'] ??
      detailMap['conversation_id'] ??
      response.headers['x-agent-conversation-id']
    )?.toString().trim();
    final detail = rawDetail is Map
        ? (rawDetail['message'] ?? rawDetail['detail'])?.toString().trim()
        : rawDetail?.toString().trim();

    if (response.statusCode == 401) {
      throw AgentAssistantException(
        'Your owner session may have expired. Sign in again and retry.',
        statusCode: response.statusCode,
        conversationId: conversationId?.isNotEmpty == true ? conversationId : null,
      );
    }
    if (response.statusCode == 403) {
      throw AgentAssistantException(
        detail?.isNotEmpty == true
            ? detail!
            : 'This assistant feature is not available on your current plan or settings.',
        statusCode: response.statusCode,
        conversationId: conversationId?.isNotEmpty == true ? conversationId : null,
      );
    }
    if (response.statusCode == 503) {
      throw AgentAssistantException(
        detail?.isNotEmpty == true
            ? detail!
            : 'The Retail Mind AI agent is not enabled on this backend.',
        statusCode: 503,
        conversationId: conversationId?.isNotEmpty == true ? conversationId : null,
      );
    }
    if (response.statusCode == 404) {
      throw const AgentAssistantException(
        'The AI agent API is not available on this backend deployment yet.',
        statusCode: 404,
      );
    }
    throw AgentAssistantException(
      detail?.isNotEmpty == true
          ? detail!
          : 'The AI assistant request failed (HTTP ' +
              response.statusCode.toString() +
              ').',
      statusCode: response.statusCode,
      conversationId: conversationId?.isNotEmpty == true ? conversationId : null,
    );
  }

  static Future<Map<String, dynamic>> getCapabilities() async {
    final response = await ApiClient.getJson(capabilitiesPath);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    return _decodeMap(response);
  }

  static Future<Map<String, dynamic>> getControlCenter() async {
    final response = await ApiClient.getJson('$_base/control-center');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    return _decodeMap(response);
  }

  static Future<Map<String, dynamic>> updateSettings(
    Map<String, bool> settings,
  ) async {
    if (settings.isEmpty) {
      throw const AgentAssistantException('Choose at least one setting to update.');
    }
    final response = await ApiClient.putJson('$_base/settings', settings);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    return _decodeMap(response);
  }

  static Future<AgentChatResponse> sendMessage(
    String message, {
    String? conversationId,
    String languageCode = 'auto',
  }) async {
    final cleanMessage = message.trim();
    if (cleanMessage.isEmpty) {
      throw const AgentAssistantException('Enter a message for the assistant.');
    }

    final body = <String, dynamic>{
      'message': cleanMessage,
      'language_code': languageCode.trim().isEmpty ? 'auto' : languageCode,
      if (conversationId != null && conversationId.isNotEmpty)
        'conversation_id': conversationId,
    };
    final response = await ApiClient.postJson('$_base/chat', body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }

    final payload = _decodeMap(response);
    final actions = payload['pending_actions'];
    return AgentChatResponse(
      conversationId: (payload['conversation_id'] ?? conversationId ?? '')
          .toString(),
      answer: (payload['answer'] ?? '').toString(),
      pendingActions: actions is List
          ? actions
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList(growable: false)
          : const [],
      draft: payload['draft'] is Map
          ? Map<String, dynamic>.from(payload['draft'] as Map)
          : null,
      billDraft: payload['bill_draft'] is Map
          ? Map<String, dynamic>.from(payload['bill_draft'] as Map)
          : null,
    );
  }

  static Future<AgentChatResponse> sendVoice(
    String audioPath, {
    String? conversationId,
    String languageCode = 'auto',
  }) async {
    late final http.MultipartFile file;
    if (kIsWeb && audioPath.startsWith('blob:')) {
      // record_web returns an in-memory browser blob URL rather than a local
      // filesystem path. Fetch its bytes before building the multipart upload.
      final blobResponse = await http.get(Uri.parse(audioPath));
      if (blobResponse.statusCode < 200 || blobResponse.statusCode >= 300) {
        throw const AgentAssistantException(
          'The browser recording could not be read. Please record again.',
        );
      }
      if (blobResponse.bodyBytes.isEmpty) {
        throw const AgentAssistantException('The voice recording is empty.');
      }
      final contentType =
          (blobResponse.headers['content-type'] ?? '').toLowerCase();
      final extension = contentType.contains('webm')
          ? 'webm'
          : contentType.contains('mp4')
              ? 'm4a'
              : contentType.contains('wav')
                  ? 'wav'
                  : 'ogg';
      file = http.MultipartFile.fromBytes(
        'audio',
        blobResponse.bodyBytes,
        filename: 'retail-mind-owner-voice.$extension',
      );
    } else {
      file = await http.MultipartFile.fromPath(
        'audio',
        audioPath,
        filename: p.basename(audioPath),
      );
    }
    final responseStream = await ApiClient.postMultipart(
      '$_base/voice',
      {
        'language_code':
            languageCode.trim().isEmpty ? 'auto' : languageCode,
        if (conversationId != null && conversationId.isNotEmpty)
          'conversation_id': conversationId,
      },
      files: [file],
      timeout: const Duration(seconds: 90),
    );
    final response = http.Response(
      await responseStream.stream.bytesToString(),
      responseStream.statusCode,
      headers: responseStream.headers,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    final payload = _decodeMap(response);
    final actions = payload['pending_actions'];
    final transcription = payload['transcription'];
    final transcript = transcription is Map
        ? transcription['transcript']?.toString()
        : null;
    return AgentChatResponse(
      conversationId: (payload['conversation_id'] ?? conversationId ?? '')
          .toString(),
      answer: (payload['answer'] ?? '').toString(),
      transcript: transcript,
      pendingActions: actions is List
          ? actions
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList(growable: false)
          : const [],
      draft: payload['draft'] is Map
          ? Map<String, dynamic>.from(payload['draft'] as Map)
          : null,
      billDraft: payload['bill_draft'] is Map
          ? Map<String, dynamic>.from(payload['bill_draft'] as Map)
          : null,
    );
  }

  static Future<Map<String, dynamic>?> getLatestConversation() async {
    final response = await ApiClient.getJson('$_base/conversations?limit=1');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    final payload = _decodeMap(response);
    final conversations = payload['conversations'];
    if (conversations is! List || conversations.isEmpty) return null;
    final latest = conversations.first;
    if (latest is! Map) return null;
    final conversationId =
        latest['conversation_id']?.toString().trim() ?? '';
    if (conversationId.isEmpty) return null;

    final allMessages = <Map<String, dynamic>>[];
    var offset = 0;
    // Read the complete conversation in bounded pages instead of silently
    // truncating older messages at the API's 100-message page limit.
    for (var page = 0; page < 100; page++) {
      final historyResponse = await ApiClient.getJson(
        '$_base/conversations/$conversationId/messages?limit=100&offset=$offset',
      );
      if (historyResponse.statusCode < 200 ||
          historyResponse.statusCode >= 300) {
        _throwResponseError(historyResponse);
      }
      final history = _decodeMap(historyResponse);
      final pageMessages = history['messages'];
      if (pageMessages is! List || pageMessages.isEmpty) break;
      allMessages.addAll(
        pageMessages
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item)),
      );
      final nextOffset = history['next_offset'] is num
          ? (history['next_offset'] as num).toInt()
          : offset + pageMessages.length;
      if (history['has_more'] != true || nextOffset <= offset) break;
      offset = nextOffset;
    }
    return <String, dynamic>{
      'conversation_id': conversationId,
      'messages': allMessages,
    };
  }

  static Future<List<Map<String, dynamic>>> getPendingActions() async {
    final response = await ApiClient.getJson('$_base/actions/pending');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    final payload = _decodeMap(response);
    final actions = payload['actions'];
    if (actions is! List) return const [];
    return actions
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  static Future<Uint8List> synthesizeSpeech(
    String text, {
    String languageCode = 'en',
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      throw const AgentAssistantException('There is no assistant text to speak.');
    }
    final response = await ApiClient.postJson(
      '$_base/speech',
      {
        'text': cleanText,
        'language_code': languageCode.trim().isEmpty ? 'en' : languageCode,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    if (response.bodyBytes.isEmpty) {
      throw const AgentAssistantException('Sarvam returned an empty speech response.');
    }
    return response.bodyBytes;
  }

  static Future<Map<String, dynamic>> confirmAction({
    required String actionId,
    required String previewHash,
    String? workerPin,
  }) async {
    final body = <String, dynamic>{'preview_hash': previewHash};
    final cleanWorkerPin = workerPin?.trim() ?? '';
    if (cleanWorkerPin.isNotEmpty) {
      body['worker_pin'] = cleanWorkerPin;
    }
    final response = await ApiClient.postJson(
      '$_base/actions/$actionId/confirm',
      body,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    return _decodeMap(response);
  }

  static Future<void> cancelAction({required String actionId}) async {
    final response = await ApiClient.postJson(
      '$_base/actions/$actionId/cancel',
      const <String, dynamic>{},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
  }

  static Future<void> cacheOfflineDrafts(List<AgentDraft> drafts) async {
    try {
      final encoded = jsonEncode(
        drafts
            .map((d) => <String, dynamic>{
                  'draft_id': d.draftId,
                  'conversation_id': d.conversationId,
                  'workflow': d.workflow,
                  'draft_type': d.draftType,
                  'title': d.title,
                  'note': d.note,
                  'status': d.status,
                  'fields': d.fields
                      .map((f) => <String, dynamic>{
                            'key': f.key,
                            'label': f.label,
                            'type': f.type,
                            'required': f.requiredField,
                            'value': f.value,
                            'state': f.state,
                            if (f.options.isNotEmpty) 'options': f.options,
                            if (f.candidates.isNotEmpty) 'candidates': f.candidates,
                            if (f.hint != null) 'hint': f.hint,
                            if (f.error != null) 'error': f.error,
                          })
                      .toList(),
                  if (d.items != null) 'items': d.items!.map((i) => i.toJson()).toList(),
                  if (d.steps != null) 'steps': d.steps,
                  'missing_fields': d.missingFields,
                  'ambiguous_fields': d.ambiguousFields,
                  'validation_errors': d.validationErrors,
                  'requires_confirmation': d.requiresConfirmation,
                  'source_channel': d.sourceChannel,
                  'pending_action_id': d.pendingActionId,
                  'expires_at': d.expiresAt,
                  'is_offline_only': true,
                })
            .toList(),
      );
      await SecureTokenStorage.saveAgentDraftCache(encoded);
    } catch (_) {}
  }

  static Future<void> clearOfflineDraftsCache() async {
    try {
      await SecureTokenStorage.deleteAgentDraftCache();
    } catch (_) {}
  }

  static Future<List<AgentDraft>> loadOfflineDrafts() async {
    try {
      final raw = await SecureTokenStorage.readAgentDraftCache();
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((e) => AgentDraft.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<List<AgentDraft>> listDrafts({bool includeClosed = false}) async {
    final response = await ApiClient.getJson(
      '$_base/drafts?include_closed=${includeClosed ? 'true' : 'false'}',
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    final payload = _decodeMap(response);
    final drafts = payload['drafts'];
    if (drafts is! List) return const [];
    final parsed = drafts
        .whereType<Map>()
        .map((e) => AgentDraft.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final openDrafts = parsed.where((draft) =>
        draft.status != 'executed' && draft.status != 'cancelled' && draft.status != 'expired').toList();
    await cacheOfflineDrafts(openDrafts);
    return parsed;
  }

  static Future<AgentDraft> updateDraft({
    required String draftId,
    required Map<String, dynamic> values,
    List<Map<String, dynamic>>? items,
    List<Map<String, dynamic>>? steps,
  }) async {
    final response = await ApiClient.putJson(
      '$_base/drafts/$draftId',
      {
        'values': values,
        if (items != null) 'items': items,
        if (steps != null) 'steps': steps,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    final payload = _decodeMap(response);
    return AgentDraft.fromJson(
      Map<String, dynamic>.from(payload['draft'] as Map),
    );
  }

  static Future<Map<String, dynamic>> submitBillDraft({
    required String conversationId,
    required String customerName,
    required String customerPhone,
    required List<Map<String, dynamic>> items,
  }) async {
    final response = await ApiClient.postJson(
      '$_base/bill-draft/submit',
      {
        'conversation_id': conversationId,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'items': items,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    return _decodeMap(response);
  }

  static Future<AgentDraft> validateDraft(String draftId) async {
    final response = await ApiClient.postJson(
      '$_base/drafts/$draftId/validate',
      const <String, dynamic>{},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    final payload = _decodeMap(response);
    return AgentDraft.fromJson(
      Map<String, dynamic>.from(payload['draft'] as Map),
    );
  }

  static Future<Map<String, dynamic>> approveDraft(String draftId) async {
    final response = await ApiClient.postJson(
      '$_base/drafts/$draftId/approve',
      const <String, dynamic>{},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    return _decodeMap(response);
  }

  static Future<Map<String, dynamic>> executeDraft(
    String draftId, {
    String? idempotencyKey,
  }) async {
    final response = await ApiClient.postJson(
      '$_base/drafts/$draftId/execute',
      {
        if (idempotencyKey != null && idempotencyKey.isNotEmpty)
          'idempotency_key': idempotencyKey,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    return _decodeMap(response);
  }

  static Future<AgentDraft> cancelDraft(String draftId) async {
    final response = await ApiClient.postJson(
      '$_base/drafts/$draftId/cancel',
      const <String, dynamic>{},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    final payload = _decodeMap(response);
    return AgentDraft.fromJson(
      Map<String, dynamic>.from(payload['draft'] as Map),
    );
  }
}
