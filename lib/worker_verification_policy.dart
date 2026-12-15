import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'scoped_shared_preferences.dart';
import 'secure_token_storage.dart';
import 'worker_local_storage.dart';

/// A worker roster can be empty only when the server confirmed it.
/// If the app is offline and the only available cache is empty/stale, the
/// state is unknown so the owner verification gate fails closed.
class WorkerRosterSnapshot {
  const WorkerRosterSnapshot({
    required this.workers,
    required this.isAuthoritative,
  });

  final List<Map<String, dynamic>>? workers;
  final bool isAuthoritative;

  bool get hasActiveWorkers =>
      workers?.any(WorkerVerificationPolicy.isActiveWorker) ?? false;

  /// True when a live roster confirms active workers, false when a live
  /// roster confirms none, and null when there is not enough reliable data.
  bool? get confirmedHasActiveWorkers {
    if (hasActiveWorkers) return true;
    if (isAuthoritative && workers != null) return false;
    return null;
  }
}

/// Result of an online worker-PIN verification request.
class WorkerPinVerificationResult {
  const WorkerPinVerificationResult({
    this.worker,
    this.message = '',
  });

  final Map<String, dynamic>? worker;
  final String message;

  bool get isVerified => worker != null;
}

/// Centralized worker-roster policy used to decide whether Staff PIN
/// verification should be offered at sign-in/startup.
class WorkerVerificationPolicy {
  WorkerVerificationPolicy._();

  static const Duration _requestTimeout = Duration(seconds: 5);

  static bool isActiveWorker(Map<String, dynamic> worker) {
    // Keep this aligned with the app's WorkerState: workers on leave are still
    // current roster members; inactive/removed workers must not open Staff Mode.
    final rawStatus = worker['status'];
    final status = (rawStatus == null ? 'ACTIVE' : rawStatus.toString())
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[ -]+'), '_');
    return status == 'ACTIVE' || status == 'ON_LEAVE';
  }

  static Future<bool?> hasActiveWorkersForShop({required int userId}) async {
    final snapshot = await loadRoster(userId: userId);
    return snapshot.confirmedHasActiveWorkers;
  }

  /// Cold-start routing must not wait on the network. A cached roster is
  /// enough to skip or keep the staff gate; an unknown cache fails closed.
  static Future<bool?> hasActiveWorkersFromCache({required int userId}) async {
    if (userId <= 0) return null;
    final cached = await _readCachedRoster(userId);
    if (cached == null) return null;
    return cached.any(isActiveWorker);
  }

  /// Reads the authenticated backend first. A successful empty response is
  /// authoritative; network/auth/API failures are not treated as "no workers".
  static Future<WorkerRosterSnapshot> loadRoster({required int userId}) async {
    if (userId <= 0) {
      return const WorkerRosterSnapshot(workers: null, isAuthoritative: false);
    }

    try {
      final token = await SecureTokenStorage.getToken() ?? '';
      final response = await ApiClient.getJson(
        '/api/attendance/workers?user_id=$userId',
        headers: token.isNotEmpty
            ? <String, String>{'Authorization': 'Bearer $token'}
            : null,
      ).timeout(_requestTimeout);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final workers = _decodeRoster(decoded);
        if (workers != null) {
          await _cacheRoster(userId, workers);
          return WorkerRosterSnapshot(workers: workers, isAuthoritative: true);
        }
      }
    } catch (_) {
      // Use a cached roster if available, but never infer that a shop has no
      // workers from a failed request or malformed response.
    }

    final cached = await _readCachedRoster(userId);
    return WorkerRosterSnapshot(workers: cached, isAuthoritative: false);
  }

  /// Verify a PIN online. A roster cache is only for displaying worker metadata;
  /// it is never an authentication source.
  static Future<WorkerPinVerificationResult> verifyPin({
    required String pin,
  }) async {
    final candidate = pin.trim();
    if (!RegExp(r'^[0-9]{4}
    dynamic listValue;
    if (decoded is List) {
      listValue = decoded;
    } else if (decoded is Map && decoded['workers'] is List) {
      listValue = decoded['workers'];
    } else if (decoded is Map && decoded['data'] is List) {
      listValue = decoded['data'];
    } else {
      return null;
    }

    final rows = List<dynamic>.from(listValue as List);
    if (rows.any((row) => row is! Map)) return null;
    return rows
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  static Future<void> _cacheRoster(
    int userId,
    List<Map<String, dynamic>> workers,
  ) async {
    try {
      final encoded = jsonEncode(workers);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        WorkerLocalStorage.getWorkerPreferenceKey(userId),
        encoded,
      );
      await prefs.setString(
        WorkerLocalStorage.getLegacyWorkerKey(userId),
        encoded,
      );
      // Cache public worker metadata only. Staff PIN verification always goes
      // to the backend and never trusts this roster cache.
      await ScopedSharedPreferences.setString('workers_json', encoded);
    } catch (_) {
      // A cache write failure must not turn a successful live response into an
      // unknown roster or block navigation.
    }
  }

  static Future<List<Map<String, dynamic>>?> _readCachedRoster(
    int userId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = <String>[
        WorkerLocalStorage.getWorkerPreferenceKey(userId),
        WorkerLocalStorage.getLegacyWorkerKey(userId),
        'user_${userId}_workers_json',
      ];

      for (final key in keys) {
        final raw = prefs.getString(key);
        if (raw == null || raw.trim().isEmpty) continue;
        try {
          final decoded = _decodeRoster(jsonDecode(raw));
          if (decoded != null) return decoded;
        } catch (_) {
          continue;
        }
      }
    } catch (_) {
      // No usable local roster.
    }
    return null;
  }
}
).hasMatch(candidate)) {
      return const WorkerPinVerificationResult(
        message: 'Enter a valid 4-digit numeric Staff PIN.',
      );
    }

    try {
      final response = await ApiClient.postJson(
        '/auth/verify-worker-pin',
        <String, dynamic>{'pin': candidate},
      ).timeout(_requestTimeout);
      return parsePinVerificationResponse(
        statusCode: response.statusCode,
        responseBody: response.body,
      );
    } on TimeoutException {
      return const WorkerPinVerificationResult(
        message: 'Staff PIN verification timed out. Please try again.',
      );
    } catch (_) {
      return const WorkerPinVerificationResult(
        message: 'Unable to reach Retail Mind. Connect to the internet and try again.',
      );
    }
  }

  /// Parses the minimal identity response separately so the response contract
  /// can be tested without making a network request.
  static WorkerPinVerificationResult parsePinVerificationResponse({
    required int statusCode,
    required String responseBody,
  }) {
    if (statusCode == 200) {
      try {
        final decoded = jsonDecode(responseBody);
        if (decoded is Map &&
            decoded['verified'] == true &&
            decoded['worker'] is Map) {
          final worker = Map<String, dynamic>.from(decoded['worker'] as Map);
          final id = int.tryParse(worker['id']?.toString() ?? '');
          if (id != null && id > 0) {
            final rawName = worker['name']?.toString().trim() ?? '';
            return WorkerPinVerificationResult(
              worker: <String, dynamic>{
                'id': id,
                'name': rawName.isEmpty ? 'Staff' : rawName,
              },
            );
          }
        }
      } catch (_) {
        // Malformed JSON is not a successful verification.
      }
      return const WorkerPinVerificationResult(
        message: 'The server returned an invalid Staff Login response.',
      );
    }

    if (statusCode == 403) {
      return const WorkerPinVerificationResult(message: '❌ Invalid Staff PIN');
    }
    if (statusCode == 409) {
      return const WorkerPinVerificationResult(
        message: 'This PIN is assigned to multiple staff accounts. Ask the owner to assign unique PINs.',
      );
    }
    if (statusCode == 429) {
      return const WorkerPinVerificationResult(
        message: 'Too many PIN attempts. Please wait a minute and try again.',
      );
    }
    if (statusCode == 401) {
      return const WorkerPinVerificationResult(
        message: 'Your owner session has expired. Please log in again.',
      );
    }
    return const WorkerPinVerificationResult(
      message: 'Unable to verify Staff PIN right now. Please try again.',
    );
  }

  static List<Map<String, dynamic>>? _decodeRoster(dynamic decoded) {
    dynamic listValue;
    if (decoded is List) {
      listValue = decoded;
    } else if (decoded is Map && decoded['workers'] is List) {
      listValue = decoded['workers'];
    } else if (decoded is Map && decoded['data'] is List) {
      listValue = decoded['data'];
    } else {
      return null;
    }

    final rows = List<dynamic>.from(listValue as List);
    if (rows.any((row) => row is! Map)) return null;
    return rows
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  static Future<void> _cacheRoster(
    int userId,
    List<Map<String, dynamic>> workers,
  ) async {
    try {
      final encoded = jsonEncode(workers);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        WorkerLocalStorage.getWorkerPreferenceKey(userId),
        encoded,
      );
      await prefs.setString(
        WorkerLocalStorage.getLegacyWorkerKey(userId),
        encoded,
      );
      // Staff PIN login already reads this user-scoped cache when offline.
      await ScopedSharedPreferences.setString('workers_json', encoded);
    } catch (_) {
      // A cache write failure must not turn a successful live response into an
      // unknown roster or block navigation.
    }
  }

  static Future<List<Map<String, dynamic>>?> _readCachedRoster(
    int userId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = <String>[
        WorkerLocalStorage.getWorkerPreferenceKey(userId),
        WorkerLocalStorage.getLegacyWorkerKey(userId),
        'user_${userId}_workers_json',
      ];

      for (final key in keys) {
        final raw = prefs.getString(key);
        if (raw == null || raw.trim().isEmpty) continue;
        try {
          final decoded = _decodeRoster(jsonDecode(raw));
          if (decoded != null) return decoded;
        } catch (_) {
          continue;
        }
      }
    } catch (_) {
      // No usable local roster.
    }
    return null;
  }
}
