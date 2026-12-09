import '../tour_step.dart';

/// Tour steps for the Inventory feature.
class InventoryTourSteps {
  static final List<TourStep> steps = [
    TourStep(
      id: 'inventory_welcome',
      featureId: 'inventory',
      title: 'Welcome to Inventory',
      description: 'This is where you manage your products and stock. Let\'s learn how to add your first product.',
      voiceText: 'ఇది మీ ఇన్వెంటరీ పేజీ. ఇక్కడ మీ ఉత్పత్తులు మరియు స్టాక్ నిర్వహిస్తారు.',
      targetWidgetKey: 'add_product_button',
      action: TourAction.highlight,
      skippable: true,
    ),
    TourStep(
      id: 'inventory_name',
      featureId: 'inventory',
      title: 'Product Name',
      description: 'Enter a clear name for your product. This is what customers will see on bills.',
      voiceText: 'మీ ఉత్పత్తికి స్పష్టమైన పేరు నమోదు చేయండి.',
      targetWidgetKey: 'product_name_field',
      action: TourAction.input,
      skippable: true,
    ),
    TourStep(
      id: 'inventory_pricing',
      featureId: 'inventory',
      title: 'Set Prices',
      description: 'Enter the selling price (what customer pays) and optionally the buy price (what you paid).',
      voiceText: 'విక్రయ ధర (కస్టమర్ చెల్లించేది) మరియు కొనుగోలు ధర (మీరు చెల్లించినది) నమోదు చేయండి.',
      targetWidgetKey: 'price_fields',
      action: TourAction.highlight,
      skippable: true,
    ),
    TourStep(
      id: 'inventory_stock',
      featureId: 'inventory',
      title: 'Add Stock',
      description: 'Enter how many items you have in stock. You can update this later.',
      voiceText: 'మీ వద్ద ఉన్న స్టాక్ సంఖ్య నమోదు చేయండి.',
      targetWidgetKey: 'stock_field',
      action: TourAction.input,
      skippable: true,
    ),
    TourStep(
      id: 'inventory_unit',
      featureId: 'inventory',
      title: 'Choose Unit',
      description: 'Select the unit of measurement (pieces, kg, liters, etc.).',
      voiceText: ' కొలత యూనిట్ ఎంచుకోండి (pieces, kg, liters, etc.).',
      targetWidgetKey: 'unit_dropdown',
      action: TourAction.input,
      skippable: true,
    ),
    TourStep(
      id: 'inventory_category',
      featureId: 'inventory',
      title: 'Select Category',
      description: 'Choose a category to organize your products. This helps with reports and filtering.',
      voiceText: 'మీ ఉత్పత్తులను నిర్వహించడానికి వర్గాన్ని ఎంచుకోండి.',
      targetWidgetKey: 'category_dropdown',
      action: TourAction.input,
      skippable: true,
    ),
    TourStep(
      id: 'inventory_save',
      featureId: 'inventory',
      title: 'Save Product',
      description: 'Tap Save to add this product to your inventory. You can edit it later.',
      voiceText: 'ఈ ఉత్పత్తిని మీ ఇన్వెంటరీకి జోడించడానికి సేవ్ నొక్కండి.',
      targetWidgetKey: 'save_button',
      action: TourAction.confirm,
      skippable: true,
      onComplete: () {
        // Show success message
      },
    ),
  ];
}
