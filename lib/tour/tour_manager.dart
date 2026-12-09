import 'package:shared_preferences/shared_preferences.dart';

/// Manages tour completion state and new user detection.
/// Tours are shown exactly once per feature for new users only.
class TourManager {
  static final TourManager instance = TourManager._();
  static const String _prefPrefix = 'tour_completed_';
  static const String _prefNewUser = 'is_new_user';
  static const String _prefLastActive = 'last_active_date';

  SharedPreferences? _prefs;

  TourManager._();

  /// Initialize SharedPreferences if not already done.
  Future<void> _init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  /// Check if user is new (first launch or hasn't completed onboarding).
  Future<bool> isNewUser() async {
    await _init();
    return _prefs!.getBool(_prefNewUser) ?? true;
  }

  /// Mark user as experienced (no longer new).
  /// Called after user completes onboarding or first successful task.
  Future<void> markUserAsExperienced() async {
    await _init();
    await _prefs!.setBool(_prefNewUser, false);
    await _prefs!.setString(
      _prefLastActive,
      DateTime.now().toIso8601String(),
    );
  }

  /// Check if tour has been completed for a specific feature.
  bool isTourCompleted(String featureId) {
    return _prefs?.getBool('$_prefPrefix$featureId') ?? false;
  }

  /// Check if tour should be shown for a feature.
  /// Returns true only for new users who haven't completed the tour.
  Future<bool> shouldShowTour(String featureId) async {
    await _init();
    final isNew = await isNewUser();
    if (!isNew) return false;
    return !isTourCompleted(featureId);
  }

  /// Mark tour as completed for a specific feature.
  Future<void> markTourCompleted(String featureId) async {
    await _init();
    await _prefs!.setBool('$_prefPrefix$featureId', true);
  }

  /// Mark multiple tours as completed at once.
  Future<void> markToursCompleted(List<String> featureIds) async {
    await _init();
    for (final featureId in featureIds) {
      await _prefs!.setBool('$_prefPrefix$featureId', true);
    }
  }

  /// Reset all tours (for testing or user request).
  Future<void> resetAllTours() async {
    await _init();
    final keys = _prefs!.getKeys();
    for (final key in keys) {
      if (key.startsWith(_prefPrefix)) {
        await _prefs!.remove(key);
      }
    }
    await _prefs!.setBool(_prefNewUser, true);
  }

  /// Reset specific tour.
  Future<void> resetTour(String featureId) async {
    await _init();
    await _prefs!.remove('$_prefPrefix$featureId');
  }

  /// Get all completed tour IDs.
  Set<String> getCompletedTours() {
    if (_prefs == null) return {};
    final keys = _prefs!.getKeys();
    return keys
        .where((key) => key.startsWith(_prefPrefix))
        .map((key) => key.substring(_prefPrefix.length))
        .toSet();
  }

  /// Get completion status for all tours.
  Map<String, bool> getTourStatus() {
    if (_prefs == null) return {};
    final keys = _prefs!.getKeys();
    final status = <String, bool>{};
    for (final key in keys) {
      if (key.startsWith(_prefPrefix)) {
        final featureId = key.substring(_prefPrefix.length);
        status[featureId] = _prefs!.getBool(key) ?? false;
      }
    }
    return status;
  }

  /// Check if user has been active recently (for re-engagement).
  Future<bool> isRecentlyActive({Duration threshold = const Duration(days: 7)}) async {
    await _init();
    final lastActive = _prefs!.getString(_prefLastActive);
    if (lastActive == null) return false;
    
    try {
      final lastActiveDate = DateTime.parse(lastActive);
      final now = DateTime.now();
      return now.difference(lastActiveDate) < threshold;
    } catch (e) {
      return false;
    }
  }

  /// Update last active timestamp.
  Future<void> updateLastActive() async {
    await _init();
    await _prefs!.setString(
      _prefLastActive,
      DateTime.now().toIso8601String(),
    );
  }
}
