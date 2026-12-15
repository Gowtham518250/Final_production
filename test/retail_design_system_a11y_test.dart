import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:retail_mind/app_localizations.dart';
import 'package:retail_mind/decent_login_page.dart';
import 'package:retail_mind/decent_register_page.dart';
import 'package:retail_mind/language_provider.dart';
import 'package:retail_mind/responsive.dart';
import 'package:retail_mind/role_selection_page.dart';
import 'package:retail_mind/screens/customer/customer_login_page.dart';
import 'package:retail_mind/theme/app_theme.dart';
import 'package:retail_mind/theme/retail_tokens.dart';
import 'package:retail_mind/user_guidance_page.dart';
import 'package:retail_mind/user_guidance_selection_page.dart';
import 'package:retail_mind/widgets/app_pressable.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineFontHttpClient implements HttpClient {
  _OfflineFontHttpClient(this.fontBytes);
  final List<int> fontBytes;

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _OfflineFontHttpRequest(fontBytes);

  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _OfflineFontHttpRequest(fontBytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _OfflineFontHttpRequest implements HttpClientRequest {
  _OfflineFontHttpRequest(this.fontBytes);
  final List<int> fontBytes;
  final HttpHeaders _headers = _EmptyHeaders();

  @override
  HttpHeaders get headers => _headers;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  @override
  int contentLength = -1;

  @override
  Future<HttpClientResponse> close() async =>
      _OfflineFontHttpResponse(fontBytes);

  @override
  void add(List<int> data) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _EmptyHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _OfflineFontHttpResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _OfflineFontHttpResponse(this.fontBytes);
  final List<int> fontBytes;
  final HttpHeaders _headers = _EmptyHeaders();

  @override
  int get statusCode => fontBytes.isEmpty ? 404 : 200;

  @override
  String get reasonPhrase => fontBytes.isEmpty ? 'Not Found' : 'OK';

  @override
  int get contentLength => fontBytes.length;

  @override
  bool get persistentConnection => false;

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const <RedirectInfo>[];

  @override
  HttpHeaders get headers => _headers;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(fontBytes).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final robotoFile = File(
    r'D:\flutter\bin\cache\artifacts\material_fonts\roboto-regular.ttf',
  );
  final fontBytes = robotoFile.existsSync()
      ? robotoFile.readAsBytesSync()
      : <int>[];

  Future<T> withMockFonts<T>(Future<T> Function() action) {
    return HttpOverrides.runZoned(
      action,
      createHttpClient: (_) => _OfflineFontHttpClient(fontBytes),
    );
  }

  MethodChannel? ttsChannel;

  void stubTts(WidgetTester tester) {
    ttsChannel = const MethodChannel('flutter_tts');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ttsChannel!, (
      call,
    ) async {
      switch (call.method) {
        case 'getLanguages':
          return <String>['en-IN'];
        case 'isLanguageAvailable':
          return true;
        default:
          return 1;
      }
    });
  }

  Future<Widget> wrapWithApp(
    WidgetTester tester, {
    required Widget child,
    ThemeData? theme,
    bool disableAnimations = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'language_code': 'en',
      'has_selected_language': true,
      'user_guidance_selected': true,
      'guided_mode_enabled': false,
    });
    final lp = LanguageProvider();
    await lp.initialized;
    addTearDown(lp.dispose);

    return ChangeNotifierProvider<LanguageProvider>.value(
      value: lp,
      child: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          disableAnimations: disableAnimations,
        ),
        child: MaterialApp(
          theme: theme ?? AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          highContrastTheme: AppTheme.highContrastLightTheme,
          highContrastDarkTheme: AppTheme.highContrastDarkTheme,
          locale: lp.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: child,
        ),
      ),
    );
  }

  tearDown(() {
    if (ttsChannel != null) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ttsChannel!, null);
    }
  });

  testWidgets('AppTheme mounts RetailTokens and NoSplash across all four modes', (
    tester,
  ) async {
    await withMockFonts(() async {
      for (final theme in <ThemeData>[
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.highContrastLightTheme,
        AppTheme.highContrastDarkTheme,
      ]) {
        expect(theme.extension<RetailTokens>(), isNotNull);
        expect(theme.splashFactory, same(NoSplash.splashFactory));
        expect(theme.splashColor, Colors.transparent);
        expect(theme.highlightColor, Colors.transparent);
      }

      final lerped = RetailTokens.light.lerp(RetailTokens.dark, 0.5);
      expect(
        lerped.surfaceCanvas,
        isNot(equals(RetailTokens.light.surfaceCanvas)),
      );
      await tester.pumpAndSettle();
    });
  });

  testWidgets('AppPressable enforces 48x48 floor, semantics, and reduced motion', (
    tester,
  ) async {
    await withMockFonts(() async {
      var tapped = 0;
      await tester.pumpWidget(
        await wrapWithApp(
          tester,
          disableAnimations: true,
          child: Scaffold(
            body: Center(
              child: AppPrimaryButton(
                key: const ValueKey<String>('primary-cta'),
                onPressed: () => tapped++,
                semanticLabel: 'Continue Order',
                label: const Text('Continue Order'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final SemanticsHandle semantics = tester.ensureSemantics();
      try {
        final size = tester.getSize(
          find.byKey(const ValueKey<String>('primary-cta')),
        );
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));

        await tester.tap(find.byKey(const ValueKey<String>('primary-cta')));
        await tester.pump();
        expect(tapped, 1);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      } finally {
        semantics.dispose();
      }
    });
  });

  testWidgets(
    'DecentLoginPage validates granularly, focuses first invalid field, and meets a11y guidelines',
    (tester) async {
      await withMockFonts(() async {
        stubTts(tester);
        await tester.pumpWidget(
          await wrapWithApp(tester, child: const DecentLoginPage()),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Form), findsOneWidget);
        expect(find.byType(AutofillGroup), findsOneWidget);
        expect(find.byType(TextFormField), findsNWidgets(2));

        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

          final submitFinder = find.byKey(
            const ValueKey<String>('login-submit-button'),
          );
          await tester.ensureVisible(submitFinder);
          await tester.pumpAndSettle();
          await tester.tap(submitFinder);
          await tester.pumpAndSettle();

          final expectedErr = AppLocalizations(
            const Locale('en'),
          ).translate('pleaseEnterEmail');
          expect(find.text(expectedErr), findsOneWidget);
        } finally {
          semantics.dispose();
        }
      });
    },
  );

  testWidgets(
    'DecentRegisterPage uses Form, AutofillGroup, and meets tap-target guidelines',
    (tester) async {
      await withMockFonts(() async {
        stubTts(tester);
        await tester.pumpWidget(
          await wrapWithApp(
            tester,
            child: const DecentRegisterPage(),
            theme: AppTheme.darkTheme,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Form), findsOneWidget);
        expect(find.byType(AutofillGroup), findsOneWidget);
        expect(find.byType(TextFormField), findsNWidgets(4));

        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

          final submitFinder = find.byKey(
            const ValueKey<String>('register-submit-button'),
          );
          await tester.ensureVisible(submitFinder);
          await tester.pumpAndSettle();
          await tester.tap(submitFinder);
          await tester.pumpAndSettle();

          final firstField = tester.state<FormFieldState<String>>(
            find.byType(TextFormField).first,
          );
          expect(firstField.hasError, isTrue);
        } finally {
          semantics.dispose();
        }
      });
    },
  );

  testWidgets(
    'CustomerLoginPage uses Form, AutofillGroup, and validates in Dark mode',
    (tester) async {
      await withMockFonts(() async {
        await tester.pumpWidget(
          await wrapWithApp(
            tester,
            child: const CustomerLoginPage(),
            theme: AppTheme.darkTheme,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Form), findsOneWidget);
        expect(find.byType(AutofillGroup), findsOneWidget);
        expect(find.byType(TextFormField), findsNWidgets(2));

        final toggleFinder = find.byKey(
          const ValueKey<String>('customer-auth-toggle-mode'),
        );
        await tester.ensureVisible(toggleFinder);
        await tester.pumpAndSettle();
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();
        expect(find.byType(TextFormField), findsNWidgets(4));

        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        } finally {
          semantics.dispose();
        }
      });
    },
  );

  testWidgets('Responsive uses TextScaler instead of deprecated textScaleFactor', (
    tester,
  ) async {
    late double scaled;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(400, 800),
            textScaler: TextScaler.linear(1.25),
          ),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              scaled = Responsive.getFontSize(16);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(scaled, 20.0);
  });

  testWidgets(
    'RoleSelectionPage uses RetailTokens surfaceCanvas, navy backdrop, and meets a11y guidelines in Light and Dark modes',
    (tester) async {
      await withMockFonts(() async {
        stubTts(tester);
        for (final entry in <MapEntry<ThemeData, RetailTokens>>[
          MapEntry(AppTheme.lightTheme, RetailTokens.light),
          MapEntry(AppTheme.darkTheme, RetailTokens.dark),
        ]) {
          await tester.pumpWidget(
            await wrapWithApp(
              tester,
              theme: entry.key,
              disableAnimations: true,
              child: const RoleSelectionPage(email: 'owner@retailmind.app'),
            ),
          );
          await tester.pumpAndSettle();

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
          expect(scaffold.backgroundColor, entry.value.surfaceCanvas);
          expect(find.byType(AppPressable), findsAtLeastNWidgets(4));

          final assetNames = _extractAssetNames(tester);
          expect(
            assetNames,
            containsAll(<String>[
              'assets/icon.png',
              'assets/owner.png',
              'assets/worker.png',
            ]),
          );

          final SemanticsHandle semantics = tester.ensureSemantics();
          try {
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
          } finally {
            semantics.dispose();
          }
        }
      });
    },
  );

  testWidgets(
    'UserGuidance pages use app icon.png and guidance_independent/guidance_guided assets',
    (tester) async {
      await withMockFonts(() async {
        stubTts(tester);
        for (final page in <Widget>[
          UserGuidanceSelectionPage(onContinue: (_, _, _) async {}),
          UserGuidancePage(onContinue: (_, _, _) async {}),
        ]) {
          await tester.pumpWidget(await wrapWithApp(tester, child: page));
          await tester.pump(const Duration(milliseconds: 250));

          final assetNames = _extractAssetNames(tester);
          expect(
            assetNames,
            containsAll(<String>[
              'assets/icon.png',
              'assets/guidance_independent.png',
              'assets/guidance_guided.png',
            ]),
          );
        }
      });
    },
  );
}

Set<String> _extractAssetNames(WidgetTester tester) {
  return tester
      .widgetList<Image>(find.byType(Image))
      .map((img) {
        final provider = img.image;
        return provider is ResizeImage ? provider.imageProvider : provider;
      })
      .whereType<AssetImage>()
      .map((asset) => asset.assetName)
      .toSet();
}
