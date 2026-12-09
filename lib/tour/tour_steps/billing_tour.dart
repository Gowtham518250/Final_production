import '../tour_step.dart';

/// Tour steps for the Billing (Sales Entry) feature.
class BillingTourSteps {
  static final List<TourStep> steps = [
    TourStep(
      id: 'billing_welcome',
      featureId: 'sales_entry',
      title: 'Welcome to Billing',
      description: 'This is where you create bills for your customers. Let\'s learn how to make your first bill step by step.',
      voiceText: 'ఇది మీ బిల్లుల పేజీ. ఇక్కడ కస్టమర్ల కోసం బిల్లులు తయారు చేస్తారు.',
      targetWidgetKey: 'product_search',
      action: TourAction.highlight,
      skippable: true,
    ),
    TourStep(
      id: 'billing_search',
      featureId: 'sales_entry',
      title: 'Find Products',
      description: 'Type a product name or scan a barcode to find items quickly. You can also add new products here.',
      voiceText: 'ఉత్పత్తి పేరు టైప్ చేయండి లేదా బార్కోడ్ స్కాన్ చేయండి.',
      targetWidgetKey: 'product_search_field',
      action: TourAction.input,
      skippable: true,
    ),
    TourStep(
      id: 'billing_quantity',
      featureId: 'sales_entry',
      title: 'Set Quantity',
      description: 'Enter how many items the customer wants to buy. You can use decimals for items sold by weight.',
      voiceText: 'ఎన్ని వస్తువులు typename?...',
      targetWidgetKey: 'quantity_field',
      action: TourAction.input,
      skippable: true,
    ),
    TourStep(
      id: 'billing_price',
      featureId: 'sales_entry',
      title: 'Check Price',
      description: 'Review the price. It auto-fills from your inventory, but you can change it if needed.',
      voiceText: 'ధర 类型自动填写，但可以修改。',
      targetWidgetKey: 'price_field',
      action: TourAction.highlight,
      skippable: true,
    ),
    TourStep(
      id: 'billing_add',
      featureId: 'sales_entry',
      title: 'Add to Bill',
      description: 'Tap this button to add the product to the bill. You can add multiple products.',
      voiceText: 'ఈ బటన్ నొక్కి ఉత్పత్తిని బిల్లుకు జోడించండి.',
      targetWidgetKey: 'add_to_bill_button',
      action: TourAction.confirm,
      skippable: true,
    ),
    TourStep(
      id: 'billing_review',
      featureId: 'sales_entry',
      title: 'Review Bill',
      description: 'Check the bill total and items before completing. You can edit or remove items if needed.',
      voiceText: 'పూర్తి చేయడానికి ముందు బిల్ మొత్తం మరియు వస్తువులను తనిఖీ చేయండి.',
      targetWidgetKey: 'bill_summary',
      action: TourAction.highlight,
      skippable: true,
    ),
    TourStep(
      id: 'billing_complete',
      featureId: 'sales_entry',
      title: 'Complete Bill',
      description: 'When everything looks good, tap here to save the bill and generate the invoice.',
      voiceText: 'అన్నీ సరిగ్గా ఉంటే, ఈ బటన్ నొక్కి బిల్లును సేవ్ చేయండి.',
      targetWidgetKey: 'complete_bill_button',
      action: TourAction.confirm,
      skippable: true,
      onComplete: () {
        // Show success animation or message
      },
    ),
  ];
}
