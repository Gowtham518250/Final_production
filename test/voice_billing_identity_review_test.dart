import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/features/sales_entry/models/sales_item.dart';

void main() {
  group('SalesItem voice evidence review', () {
    test('identity confirmation is independent from quantity and price review', () {
      const item = SalesItem(
        id: 'voice-1',
        itemName: 'Nandini GoodLife Milk',
        displayName: 'నందిని గుడ్ లైఫ్ పాలు',
        spokenProductName: 'నందిని గుడ్ లైఫ్ పాలు',
        displayLanguage: 'te-IN',
        catalogProductName: 'Nandini GoodLife Milk',
        catalogCandidateId: 41,
        identityStatus: 'needs_confirmation',
        identityNeedsConfirmation: true,
        identityReviewed: false,
        quantityNeedsConfirmation: true,
        quantityReviewed: false,
        priceNeedsConfirmation: true,
        priceReviewed: false,
        interpretationNeedsConfirmation: true,
        interpretationReviewed: false,
        isVoiceGenerated: true,
      );

      expect(item.hasUnreviewedVoiceEvidence, isTrue);
      final identityReviewed = item.copyWith(identityReviewed: true, productId: 41);
      expect(identityReviewed.hasUnreviewedVoiceEvidence, isTrue);

      final quantityReviewed = identityReviewed.copyWith(quantityReviewed: true);
      expect(quantityReviewed.hasUnreviewedVoiceEvidence, isTrue);

      final allReviewed = quantityReviewed.copyWith(
        priceReviewed: true,
        interpretationReviewed: true,
      );
      expect(allReviewed.hasUnreviewedVoiceEvidence, isFalse);
      expect(allReviewed.productId, 41);
    });

    test('unreviewed catalogue candidate is not a stock-linked product', () {
      const item = SalesItem(
        id: 'voice-2',
        itemName: 'Almond Milk',
        catalogProductName: 'Milk',
        catalogCandidateId: 7,
        identityStatus: 'needs_confirmation',
        identityNeedsConfirmation: true,
        identityReviewed: false,
        isVoiceGenerated: true,
      );

      expect(item.productId, isNull);
      expect(item.catalogCandidateId, 7);
      expect(item.hasUnreviewedVoiceEvidence, isTrue);
    });

    test('editing the canonical product name clears stale voice/catalogue identity', () {
      const item = SalesItem(
        id: 'voice-3',
        itemName: 'Milk',
        displayName: 'పాలు',
        spokenProductName: 'పాలు',
        displayLanguage: 'te-IN',
        catalogProductName: 'Milk',
        catalogCandidateId: 9,
        productId: 9,
        identityStatus: 'verified_catalog',
        isVoiceGenerated: true,
      );

      final edited = item.copyWith(itemName: 'Milk Soda');
      expect(edited.itemName, 'Milk Soda');
      expect(edited.displayName, isEmpty);
      expect(edited.spokenProductName, isEmpty);
      expect(edited.displayLanguage, isEmpty);
      expect(edited.catalogCandidateId, isNull);
      expect(edited.catalogProductName, isNull);
      expect(edited.productId, isNull);
      expect(edited.isVoiceGenerated, isTrue);
      expect(edited.identityStatus, 'manual');
    });
  });
}
