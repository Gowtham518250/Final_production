import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/on_device_translation_policy.dart';

void main() {
  tearDown(() {
    OnDeviceTranslationPolicy.resetForTest();
  });

  test('cold start does not download missing translation models', () {
    expect(
      OnDeviceTranslationPolicy.shouldDownloadMissingModel(
        alreadyDownloaded: false,
      ),
      isFalse,
    );
    expect(OnDeviceTranslationPolicy.modelDownloadsEnabled, isFalse);
  });

  test('installed models are never treated as a download job', () {
    OnDeviceTranslationPolicy.enableBackgroundModelDownloads();
    expect(
      OnDeviceTranslationPolicy.shouldDownloadMissingModel(
        alreadyDownloaded: true,
      ),
      isFalse,
    );
  });

  test('background warmup may download missing models after first screen', () {
    OnDeviceTranslationPolicy.enableBackgroundModelDownloads();
    expect(
      OnDeviceTranslationPolicy.shouldDownloadMissingModel(
        alreadyDownloaded: false,
      ),
      isTrue,
    );
  });
}
