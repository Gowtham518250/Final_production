import '../tour_step.dart';

/// Tour steps for the Khata (Customer Credit) feature.
class KhataTourSteps {
  static final List<TourStep> steps = [
    TourStep(
      id: 'khata_welcome',
      featureId: 'khata',
      title: 'Welcome to Khata',
      description: 'This is where you track who owes you money. Let\'s learn how to add your first customer.',
      voiceText: 'ఇది మీ ఖాతా పేజీ. ఇక్కడ ఎవరు ఎంత డబ్బు బాకీ ఉన్నారో తెలుసుకోవచ్చు.',
      targetWidgetKey: 'add_customer_button',
      action: TourAction.highlight,
      skippable: true,
    ),
    TourStep(
      id: 'khata_customer_name',
      featureId: 'khata',
      title: 'Customer Name',
      description: 'Enter the customer\'s name. This helps you identify them in the list.',
      voiceText: 'కస్టమర్ పేరు నమోదు చేయండి.',
      targetWidgetKey: 'customer_name_field',
      action: TourAction.input,
      skippable: true,
    ),
    TourStep(
      id: 'khata_phone',
      featureId: 'khata',
      title: 'Phone Number',
      description: 'Enter the customer\'s phone number. This is used for WhatsApp reminders.',
      voiceText: 'కస్టమర్ ఫోన్ నంబర్ నమోదు చేయండి. ఇది WhatsApp రిమైండర్‌ల కోసం ఉపయోగించబడుతుంది.',
      targetWidgetKey: 'phone_field',
      action: TourAction.input,
      skippable: true,
    ),
    TourStep(
      id: 'khata_balance',
      featureId: 'khata',
      title: 'Initial Balance',
      description: 'Enter how much the customer currently owes you (if any).',
      voiceText: 'కస్టమర్ ప్రస్తుతం మీకు ఎంత బాకీ ఉందో నమోదు చేయండి.',
      targetWidgetKey: 'balance_field',
      action: TourAction.input,
      skippable: true,
    ),
    TourStep(
      id: 'khata_save',
      featureId: 'khata',
      title: 'Add Customer',
      description: 'Tap Add Customer to save this customer. You can update their balance later.',
      voiceText: 'ఈ కస్టమర్‌ను సేవ్ చేయడానికి కస్టమర్ జోడించండి నొక్కండి.',
      targetWidgetKey: 'add_customer_button',
      action: TourAction.confirm,
      skippable: true,
      onComplete: () {
        // Show success message
      },
    ),
    TourStep(
      id: 'khata_list',
      featureId: 'khata',
      title: 'View Customers',
      description: 'See all customers who owe you money. You can send reminders or record payments.',
      voiceText: 'మీకు డబ్బు బాకీ ఉన్న అన్ని కస్టమర్లను చూడండి.',
      targetWidgetKey: 'customer_list',
      action: TourAction.highlight,
      skippable: true,
    ),
    TourStep(
      id: 'khata_reminder',
      featureId: 'khata',
      title: 'Send Reminder',
      description: 'Send a WhatsApp reminder to customers who owe you money.',
      voiceText: 'మీకు డబ్బు బాకీ ఉన్న కస్టమర్లకు WhatsApp రిమైండర్ పంపండి.',
      targetWidgetKey: 'send_reminder_button',
      action: TourAction.highlight,
      skippable: true,
    ),
  ];
}
