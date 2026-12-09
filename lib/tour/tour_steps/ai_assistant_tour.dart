import '../tour_step.dart';

/// Tour steps for the AI Assistant feature.
class AIAssistantTourSteps {
  static final List<TourStep> steps = [
    TourStep(
      id: 'ai_welcome',
      featureId: 'ai_assistant',
      title: 'Welcome to AI Assistant',
      description: 'Ask questions about your shop in your language. The AI will help you find information quickly.',
      voiceText: 'స్వాగతం AI అసిస్టెంట్‌కి. మీ దుకాణం గురించి మీ భాషలో ప్రశ్నలు అడగండి.',
      targetWidgetKey: 'input_field',
      action: TourAction.highlight,
      skippable: true,
    ),
    TourStep(
      id: 'ai_voice',
      featureId: 'ai_assistant',
      title: 'Voice Input',
      description: 'Tap the microphone and speak your question. This is great if you prefer speaking over typing.',
      voiceText: 'మైక్రోఫోన్ నొక్కి మీ ప్రశ్నను మాట్లాడండి.',
      targetWidgetKey: 'microphone_button',
      action: TourAction.input,
      skippable: true,
    ),
    TourStep(
      id: 'ai_text',
      featureId: 'ai_assistant',
      title: 'Text Input',
      description: 'Or type your question in the box. You can ask about sales, stock, customers, and more.',
      voiceText: 'లేదా బాక్స్‌లో మీ ప్రశ్నను టైప్ చేయండి.',
      targetWidgetKey: 'text_input_field',
      action: TourAction.input,
      skippable: true,
    ),
    TourStep(
      id: 'ai_examples',
      featureId: 'ai_assistant',
      title: 'Try These Questions',
      description: 'Here are some examples:\n• "How much rice do I have?"\n• "Who owes me money?"\n• "What were today\'s sales?"',
      voiceText: 'ఈ ప్రశ్నలను ప్రయత్నించండి.',
      targetWidgetKey: 'examples_section',
      action: TourAction.info,
      skippable: true,
    ),
    TourStep(
      id: 'ai_answer',
      featureId: 'ai_assistant',
      title: 'Get Answer',
      description: 'The AI will analyze your data and give you a clear answer. Wait a moment for the response.',
      voiceText: 'AI మీ డేటాను విశ్లేషించి స్పష్టమైన సమాధానం ఇస్తుంది.',
      targetWidgetKey: 'answer_area',
      action: TourAction.highlight,
      skippable: true,
    ),
    TourStep(
      id: 'ai_language',
      featureId: 'ai_assistant',
      title: 'Change Language',
      description: 'You can change the language for voice and text responses. Tap the language selector to switch.',
      voiceText: 'వాయిస్ మరియు టెక్స్ట్ ప్రతిస్పందనల కోసం మీరు భాషను మార్చవచ్చు.',
      targetWidgetKey: 'language_selector',
      action: TourAction.highlight,
      skippable: true,
    ),
    TourStep(
      id: 'ai_done',
      featureId: 'ai_assistant',
      title: 'You\'re Ready!',
      description: 'You can now ask the AI assistant anything about your shop. Try asking a question to get started!',
      voiceText: 'మీరు ఇప్పుడు మీ దుకాణం గురించి AI అసిస్టెంట్‌ను ఏదైనా అడగవచ్చు.',
      targetWidgetKey: null,
      action: TourAction.confirm,
      skippable: true,
      onComplete: () {
        // Show success message
      },
    ),
  ];
}
