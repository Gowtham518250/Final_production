import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/user_guidance_selection_page.dart';

Finder _textIgnoringWordJoiner(String expected) => find.byWidgetPredicate(
  (widget) =>
      widget is Text && (widget.data ?? '').replaceAll('\u2060', '') == expected,
  description: 'Text("$expected") ignoring word joiner',
);

void main() {
  testWidgets('first page starts in Telugu and offers guidance choices', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('te'),
        home: UserGuidanceSelectionPage(onContinue: _ignoreSelection),
      ),
    );

    expect(
      _textIgnoringWordJoiner('మీరు యాప్‌ను ఎలా ఉపయోగించాలనుకుంటున్నారు?'),
      findsOneWidget,
    );
    expect(find.text('నేను యాప్‌ను స్వయంగా ఉపయోగించగలను'), findsOneWidget);
    expect(find.text('నాకు దశలవారీగా మార్గదర్శనం కావాలి'), findsOneWidget);
    expect(find.byIcon(Icons.language_rounded), findsOneWidget);
    expect(find.text('దశ 1 / 3'), findsOneWidget);
    expect(
      find.text('ఈ ఎంపికను తర్వాత సెట్టింగ్‌లలో మార్చవచ్చు.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.face_rounded), findsNothing);
    final continueLabel = find.text('కొనసాగించండి');
    expect(continueLabel, findsOneWidget);
    expect(tester.getRect(continueLabel).bottom, lessThan(600));
  });

  testWidgets('sends selected guided-mode choice to the app', (tester) async {
    bool? selectedMode;
    String? selectedLanguage;
    await tester.pumpWidget(
      MaterialApp(
        home: UserGuidanceSelectionPage(
          onContinue: (guidedMode, languageCode, _) async {
            selectedMode = guidedMode;
            selectedLanguage = languageCode;
          },
        ),
      ),
    );

    await tester.ensureVisible(find.text('నాకు దశలవారీగా మార్గదర్శనం కావాలి'));
    await tester.tap(find.text('నాకు దశలవారీగా మార్గదర్శనం కావాలి'));
    await tester.pump();
    await tester.tap(find.text('కొనసాగించండి'));
    await tester.pump();

    expect(selectedMode, isTrue);
    expect(selectedLanguage, 'te');
  });

  testWidgets('sends independent mode when user can use app alone', (
    tester,
  ) async {
    bool? selectedMode;
    await tester.pumpWidget(
      MaterialApp(
        home: UserGuidanceSelectionPage(
          onContinue: (guidedMode, _, _) async {
            selectedMode = guidedMode;
          },
        ),
      ),
    );

    await tester.ensureVisible(find.text('నేను యాప్‌ను స్వయంగా ఉపయోగించగలను'));
    await tester.tap(find.text('నేను యాప్‌ను స్వయంగా ఉపయోగించగలను'));
    await tester.pump();
    await tester.tap(find.text('కొనసాగించండి'));
    await tester.pump();

    expect(selectedMode, isFalse);
  });

  testWidgets('language choice and Continue fit a narrow mobile viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    bool? selectedMode;
    String? selectedLanguage;
    await tester.pumpWidget(
      MaterialApp(
        home: UserGuidanceSelectionPage(
          onContinue: (guidedMode, languageCode, _) async {
            selectedMode = guidedMode;
            selectedLanguage = languageCode;
          },
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('కొనసాగించండి'), findsOneWidget);
    expect(
      _textIgnoringWordJoiner('మీరు యాప్‌ను ఎలా ఉపయోగించాలనుకుంటున్నారు?'),
      findsOneWidget,
    );

    // The current screen uses a horizontally scrolling chip rail rather
    // than a popup menu. Verify that language chips switch the page copy.
    await tester.ensureVisible(find.text('English'));
    await tester.tap(find.text('English'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    // Selecting English should switch the title and both choice labels.
    expect(
      _textIgnoringWordJoiner('How would you like to use the app?'),
      findsOneWidget,
    );
    expect(
      _textIgnoringWordJoiner('మీరు యాప్‌ను ఎలా ఉపయోగించాలనుకుంటున్నారు?'),
      findsNothing,
    );
    expect(find.byIcon(Icons.language_rounded), findsOneWidget);
    expect(find.text('I can use the app on my own'), findsOneWidget);
    expect(find.text('I need step-by-step guidance'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);

    // Restore Telugu and complete the guided-mode selection.
    await tester.ensureVisible(find.text('తెలుగు'));
    await tester.tap(find.text('తెలుగు'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(
      _textIgnoringWordJoiner('మీరు యాప్‌ను ఎలా ఉపయోగించాలనుకుంటున్నారు?'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('నాకు దశలవారీగా మార్గదర్శనం కావాలి'));
    await tester.tap(find.text('నాకు దశలవారీగా మార్గదర్శనం కావాలి'));
    await tester.pump();
    await tester.tap(find.text('కొనసాగించండి'));
    await tester.pump();

    expect(selectedMode, isTrue);
    expect(selectedLanguage, 'te');
  });

  testWidgets('Skip continues without guided mode', (tester) async {
    bool? selectedMode;
    await tester.pumpWidget(
      MaterialApp(
        home: UserGuidanceSelectionPage(
          onContinue: (guidedMode, _, _) async {
            selectedMode = guidedMode;
          },
        ),
      ),
    );

    await tester.tap(find.text('దాటవేయి'));
    await tester.pump();

    expect(selectedMode, isFalse);
  });
}

Future<void> _ignoreSelection(bool _, String _, BuildContext _) async {}
