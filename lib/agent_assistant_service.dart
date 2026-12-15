import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;

import 'package:http/http.dart' as http;

import 'api_client.dart';

class AgentAssistantException implements Exception {
  final String message;
  final int? statusCode;

  const AgentAssistantException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class AgentChatResponse {
  final String conversationId;
  final String answer;
  final List<Map<String, dynamic>> pendingActions;
  final String? transcript;

  /// Partly understood bill (customer/items with the fields still missing).
  /// The chat page renders it as an editable form instead of asking again.
  final Map<String, dynamic>? billDraft;

  /// Editable form for any other unfinished action (Khata, stock, attendance,
  /// online order, invoice payment). Described by the server as typed fields.
  final Map<String, dynamic>? draft;

  const AgentChatResponse({
    required this.conversationId,
    required this.answer,
    required this.pendingActions,
    this.transcript,
    this.billDraft,
    this.draft,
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
    final detail = rawDetail is Map
        ? (rawDetail['message'] ?? rawDetail['detail'])?.toString().trim()
        : rawDetail?.toString().trim();

    if (response.statusCode == 401) {
      throw AgentAssistantException(
        'Your owner session may have expired. Sign in again and retry.',
        statusCode: response.statusCode,
      );
    }
    if (response.statusCode == 403) {
      throw AgentAssistantException(
        detail?.isNotEmpty == true
            ? detail!
            : 'This assistant feature is not available on your current plan or settings.',
        statusCode: response.statusCode,
      );
    }
    if (response.statusCode == 503) {
      throw AgentAssistantException(
        detail?.isNotEmpty == true
            ? detail!
            : 'The Retail Mind AI agent is not enabled on this backend.',
        statusCode: 503,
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
          : 'The AI assistant request failed (HTTP ${response.statusCode}).',
      statusCode: response.statusCode,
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
      billDraft: _parseBillDraft(payload),
      draft: _parseFormDraft(payload),
      pendingActions: actions is List
          ? actions
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList(growable: false)
          : const [],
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
      billDraft: _parseBillDraft(payload),
      draft: _parseFormDraft(payload),
      pendingActions: actions is List
          ? actions
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList(growable: false)
          : const [],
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

    final historyResponse = await ApiClient.getJson(
      '$_base/conversations/$conversationId/messages?limit=50',
    );
    if (historyResponse.statusCode < 200 ||
        historyResponse.statusCode >= 300) {
      _throwResponseError(historyResponse);
    }
    return _decodeMap(historyResponse);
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
    final normalizedPin = workerPin?.trim();
    final response = await ApiClient.postJson(
      '$_base/actions/$actionId/confirm',
      {
        'preview_hash': previewHash,
        if (normalizedPin != null && normalizedPin.isNotEmpty)
          'worker_pin': normalizedPin,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    return _decodeMap(response);
  }

  static Map<String, dynamic>? _parseBillDraft(Map<String, dynamic> payload) {
    final draft = payload['bill_draft'];
    if (draft is! Map) return null;
    final items = draft['items'];
    if (items is! List || items.isEmpty) return null;
    return Map<String, dynamic>.from(draft);
  }

  static Map<String, dynamic>? _parseFormDraft(Map<String, dynamic> payload) {
    final draft = payload['draft'];
    if (draft is! Map) return null;
    final fields = draft['fields'];
    if (fields is! List || fields.isEmpty) return null;
    return Map<String, dynamic>.from(draft);
  }

  /// Sends an owner-completed form for any non-bill action. The server
  /// re-validates it and returns the normal pending action to confirm.
  static Future<Map<String, dynamic>> submitDraft({
    required String conversationId,
    required String draftType,
    required Map<String, dynamic> values,
  }) async {
    if (conversationId.isEmpty) {
      throw const AgentAssistantException(
        'Start the conversation again before saving this form.',
      );
    }
    final response = await ApiClient.postJson(
      '$_base/drafts/submit',
      {
        'conversation_id': conversationId,
        'draft_type': draftType,
        'values': values,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    final payload = _decodeMap(response);
    final action = payload['action'];
    if (action is! Map) {
      throw const AgentAssistantException(
        'The preview could not be prepared. Please try again.',
      );
    }
    return Map<String, dynamic>.from(action);
  }

  /// Sends the owner's edited bill form. The server re-validates every field
  /// and returns the normal pending action (still needs owner confirmation).
  static Future<Map<String, dynamic>> submitBillDraft({
    required String conversationId,
    required Map<String, dynamic> fields,
  }) async {
    if (conversationId.isEmpty) {
      throw const AgentAssistantException(
        'Start the conversation again before saving this bill.',
      );
    }
    final response = await ApiClient.postJson(
      '$_base/bill-draft/submit',
      {...fields, 'conversation_id': conversationId},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    final payload = _decodeMap(response);
    final action = payload['action'];
    if (action is! Map) {
      throw const AgentAssistantException(
        'The bill preview could not be prepared. Please try again.',
      );
    }
    return Map<String, dynamic>.from(action);
  }

  /// Lists saved, shop-scoped assistant drafts that still need owner action.
  static Future<List<Map<String, dynamic>>> getPersistentDrafts() async {
    final response = await ApiClient.getJson('$_base/drafts');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    final payload = _decodeMap(response);
    final drafts = payload['drafts'];
    if (drafts is! List) return const [];
    return drafts
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  static Future<Map<String, dynamic>> approvePersistentDraft({
    required String draftId,
  }) async {
    final response = await ApiClient.postJson(
      '$_base/drafts/$draftId/approve',
      const <String, dynamic>{},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    return _decodeMap(response);
  }

  /// Executes an owner-approved persistent draft. Worker PINs are sent as a
  /// separate secure field and are never included in chat content or draft data.
  static Future<Map<String, dynamic>> executePersistentDraft({
    required String draftId,
    required String idempotencyKey,
    String? workerPin,
  }) async {
    final normalizedKey = idempotencyKey.trim();
    if (normalizedKey.isEmpty) {
      throw const AgentAssistantException(
        'A stable execution key is required. Please retry from the draft card.',
      );
    }
    final normalizedPin = workerPin?.trim();
    final response = await ApiClient.postJson(
      '$_base/drafts/$draftId/execute',
      {
        'idempotency_key': normalizedKey,
        if (normalizedPin != null && normalizedPin.isNotEmpty)
          'worker_pin': normalizedPin,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
    return _decodeMap(response);
  }

  static Future<void> cancelPersistentDraft({
    required String draftId,
  }) async {
    final response = await ApiClient.postJson(
      '$_base/drafts/$draftId/cancel',
      const <String, dynamic>{},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwResponseError(response);
    }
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
}
