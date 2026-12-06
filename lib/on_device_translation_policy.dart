/// Controls when large on-device ML Kit translation models may download.
///
/// English + Indic models are tens of megabytes each. Downloading them while
/// the first screen is building freezes low-end phones for minutes. Keep
/// downloads off until the first interactive frame has settled.
class OnDeviceTranslationPolicy {
  OnDeviceTranslationPolicy._();

  static bool _modelDownloadsEnabled = false;

  static bool get modelDownloadsEnabled => _modelDownloadsEnabled;

  static void enableBackgroundModelDownloads() {
    _modelDownloadsEnabled = true;
  }

  /// Test-only: restore the conservative cold-start default.
  static void resetForTest({bool downloadsEnabled = false}) {
    _modelDownloadsEnabled = downloadsEnabled;
  }

  static bool shouldDownloadMissingModel({required bool alreadyDownloaded}) {
    if (alreadyDownloaded) return false;
    return _modelDownloadsEnabled;
  }
}
