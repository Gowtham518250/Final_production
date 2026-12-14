// Manual screenshot capture harness; invoke explicitly with:
// flutter test tool/capture_screenshots_test.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:retail_mind/app_theme_controller.dart';
import 'package:retail_mind/chatbot_page.dart';
import 'package:retail_mind/dashboard_page.dart';
import 'package:retail_mind/decent_login_page.dart';
import 'package:retail_mind/decent_register_page.dart';
import 'package:retail_mind/features/ai_query/screens/ai_query_screen.dart';
import 'package:retail_mind/features/ai_query/widgets/ai_loading_indicator.dart';
import 'package:retail_mind/inventory_page.dart';
import 'package:retail_mind/khata_page.dart';
import 'package:retail_mind/language_provider.dart';
import 'package:retail_mind/language_selection_page.dart';
import 'package:retail_mind/visual_widgets.dart' show AppColors;
import 'package:retail_mind/purchase_orders_page.dart';
import 'package:retail_mind/sales_entry_page.dart';
import 'package:retail_mind/screens/customer/customer_login_page.dart';
import 'package:retail_mind/screens/owner/online_orders_tab.dart';
import 'package:retail_mind/screens/owner/online_store_hub_page.dart';
import 'package:retail_mind/user_guidance_selection_page.dart';
import 'package:retail_mind/widgets/live_ai_voice_indicator.dart';

/// Set RETAIL_MIND_SCREENSHOT_DIR to override the default output folder.
String get _outDir {
  final configured = Platform.environment['RETAIL_MIND_SCREENSHOT_DIR']?.trim();
  if (configured != null && configured.isNotEmpty) return configured;
  return [Directory.current.path, 'screenshots'].join(Platform.pathSeparator);
}

class _MockHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _MockHttpClient(super.createHttpClient(context));
}

class _MockHttpClient implements HttpClient {
  final HttpClient _fontClient;

  _MockHttpClient(this._fontClient);
  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;

  bool _isGoogleFontUrl(Uri url) =>
      url.host.endsWith('gstatic.com') || url.host.endsWith('googleapis.com');

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    if (_isGoogleFontUrl(url)) return _fontClient.getUrl(url);
    return _MockHttpClientRequest(url);
  }

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    if (_isGoogleFontUrl(url)) return _fontClient.openUrl(method, url);
    return _MockHttpClientRequest(url);
  }
  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    if (_isGoogleFontUrl(url)) return _fontClient.postUrl(url);
    return _MockHttpClientRequest(url);
  }
  @override
  Future<HttpClientRequest> putUrl(Uri url) async =>
      _MockHttpClientRequest(url);
  @override
  Future<HttpClientRequest> deleteUrl(Uri url) async =>
      _MockHttpClientRequest(url);
  @override
  void close({bool force = false}) {
    _fontClient.close(force: force);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientRequest implements HttpClientRequest {
  final Uri url;
  _MockHttpClientRequest(this.url);
  @override
  final HttpHeaders headers = _MockHttpHeaders();
  @override
  bool bufferOutput = true;
  @override
  int contentLength = 0;
  @override
  Encoding encoding = utf8;
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  bool persistentConnection = true;

  @override
  void add(List<int> data) {}
  @override
  void write(Object? obj) {}
  @override
  Future<HttpClientResponse> close() async => _MockHttpClientResponse(url);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  final Uri url;
  _MockHttpClientResponse(this.url);

  String _payload() {
    final p = url.path;
    if (p.contains('/api/reports/daily')) {
      return jsonEncode({
        'report': {
          'report_date': '2026-12-07',
          'gross_sales': 18450,
          'returns': 250,
          'net_sales': 18200,
          'total_collected': 15900,
          'customer_credit_outstanding': 4200,
          'total_expenses': 1150,
          'profit_estimate_available': true,
          'estimated_net_profit': 3680,
          'cost_coverage_percent': 92,
          'stock_alert_count': 3,
          'low_stock_products': [
            {'product_name': 'Sona Masoori Rice', 'current_stock': 4, 'minimum_stock': 10},
            {'product_name': 'Sunflower Oil 1L', 'current_stock': 2, 'minimum_stock': 8},
          ],
          'expiry_alert_count': 0,
          'bill_count': 24,
          'payment_collections': {'cash': 6900, 'upi': 7800, 'card': 1200},
          'sources': {'invoice_ids': [101, 102], 'payment_ids': [501], 'expense_ids': [21], 'return_ids': []},
        },
      });
    }
    if (p.contains('/api/agent/capabilities')) {
      return jsonEncode({
        'execution_enabled': true,
        'status': 'enabled',
        'access': {
          'assistant_enabled': true,
          'voice_enabled': true,
          'actions_enabled': true,
        },
        'plan': {'plan_code': 'PRO', 'plan_name': 'Pro Plan'},
      });
    }
    if (p.contains('/api/agent/pending')) {
      return jsonEncode({
        'pending_actions': [
          {
            'action_id': 'demo-bill-1',
            'status': 'PENDING',
            'preview_hash': 'abcdef0123456789' * 4,
            'preview': {
              'operation': 'CREATE_INVOICE',
              'invoice_number': 'AIM-20261207-1042',
              'customer_name': 'Ganesh Kumar',
              'customer_phone_last4': '8819',
              'total_amount': 240.0,
              'items': [
                {'product_name': 'Sona Masoori Rice', 'quantity': 2, 'unit_price': 65, 'line_total': 130.0},
                {'product_name': 'Sunflower Oil 1L', 'quantity': 1, 'unit_price': 110, 'line_total': 110.0},
              ],
            },
          },
        ],
      });
    }
    if (p.contains('/api/agent/conversations/latest')) {
      return jsonEncode({'conversation': null, 'messages': []});
    }
    if (p.contains('/products')) {
      return jsonEncode({
        'products': [
          {'id': 1, 'product_name': 'Sona Masoori Rice', 'sku': 'RICE-25', 'current_stock': 42, 'min_stock': 10, 'unit': 'kg', 'unit_price': 65, 'category': 'Grains', 'is_active': true},
          {'id': 2, 'product_name': 'Cow Ghee 500ml', 'sku': 'GHEE-500', 'current_stock': 14, 'min_stock': 5, 'unit': 'pcs', 'unit_price': 340, 'category': 'Dairy', 'is_active': true},
          {'id': 3, 'product_name': 'Sunflower Oil 1L', 'sku': 'OIL-1L', 'current_stock': 3, 'min_stock': 8, 'unit': 'pcs', 'unit_price': 145, 'category': 'Cooking Oil', 'is_active': true},
        ],
      });
    }
    if (p.contains('/khata') || p.contains('/invoices')) {
      return jsonEncode({
        'customers': [
          {'id': 1, 'customer_name': 'Ganesh Kumar', 'phone': '9347588819', 'balance': 1450.0, 'total_credit': 2450.0, 'total_paid': 1000.0},
          {'id': 2, 'customer_name': 'Ramesh Textiles', 'phone': '9848012345', 'balance': 850.0, 'total_credit': 1850.0, 'total_paid': 1000.0},
        ],
        'invoices': [
          {'id': 101, 'invoice_number': 'INV-101', 'customer_name': 'Ganesh Kumar', 'total_amount': 650.0, 'paid_amount': 650.0, 'payment_status': 'PAID', 'invoice_date': '2026-12-07'},
          {'id': 102, 'invoice_number': 'INV-102', 'customer_name': 'Walk-in Customer', 'total_amount': 280.0, 'paid_amount': 280.0, 'payment_status': 'PAID', 'invoice_date': '2026-12-07'},
        ],
        'sales': [],
      });
    }
    if (p.contains('/shop/profile')) {
      return jsonEncode({
        'shop_name': 'Sri Lakshmi Super Market',
        'shop_type': 'Grocery & Kirana',
        'phone': '9848022334',
        'location': 'Hyderabad',
      });
    }
    return jsonEncode({});
  }

  @override
  int get statusCode => 200;
  List<int> _bodyBytes() {
    if (url.host.contains('gstatic.com') ||
        url.path.endsWith('.ttf') ||
        url.path.endsWith('.otf')) {
      final fontPath = [
        _materialFontsDirectory(),
        'roboto-regular.ttf',
      ].join(Platform.pathSeparator);
      return File(fontPath).readAsBytesSync();
    }
    return utf8.encode(_payload());
  }

  @override
  int get contentLength => _bodyBytes().length;
  @override
  final HttpHeaders headers = _MockHttpHeaders();
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_bodyBytes()).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  String? value(String name) => name.toLowerCase() == 'content-type'
      ? 'application/json; charset=utf-8'
      : null;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

String _materialFontsDirectory() {
  final roots = <String>[];
  final configuredRoot = Platform.environment['FLUTTER_ROOT']?.trim();
  if (configuredRoot != null && configuredRoot.isNotEmpty) {
    roots.add(configuredRoot);
  }

  // In CI, derive the Flutter SDK root from the Dart executable path:
  // <flutter>/bin/cache/dart-sdk/bin/dart.
  var directory = File(Platform.resolvedExecutable).absolute.parent;
  for (var depth = 0; depth < 8; depth++) {
    roots.add(directory.path);
    directory = directory.parent;
  }

  for (final root in roots) {
    final candidate = [
      root,
      'bin',
      'cache',
      'artifacts',
      'material_fonts',
    ].join(Platform.pathSeparator);
    if (Directory(candidate).existsSync()) return candidate;
  }
  throw StateError(
    'Flutter Material font assets not found. Set FLUTTER_ROOT to the Flutter SDK directory.',
  );
}

Future<void> _loadFonts() async {
  final fontRoot = _materialFontsDirectory();
  Future<ByteData> readFont(String name) async {
    final requestedName = name.toLowerCase();
    File? matchingFile;
    for (final entry in Directory(fontRoot).listSync()) {
      if (entry is File &&
          entry.uri.pathSegments.last.toLowerCase() == requestedName) {
        matchingFile = entry;
        break;
      }
    }
    final fontFile = matchingFile ??
        File([fontRoot, name].join(Platform.pathSeparator));
    if (!fontFile.existsSync()) {
      throw FileSystemException(
        'Required screenshot font was not found',
        fontFile.path,
      );
    }
    final bytes = await fontFile.readAsBytes();
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }

  final iconLoader = FontLoader('MaterialIcons')
    ..addFont(readFont('materialicons-regular.otf'));
  await iconLoader.load();

  for (final family in ['Roboto', 'Poppins', 'Inter', 'DancingScript']) {
    final loader = FontLoader(family)
      ..addFont(readFont('roboto-regular.ttf'))
      ..addFont(readFont('roboto-medium.ttf'))
      ..addFont(readFont('roboto-bold.ttf'));
    await loader.load();
  }
}

void _setupMethodChannelMocks() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
    (call) async {
      if (call.method == 'readAll') return <String, String>{};
      if (call.method == 'containsKey') return false;
      return null;
    },
  );
  messenger.setMockMethodCallHandler(const MethodChannel('flutter_tts'), (
    call,
  ) async {
    if (call.method == 'getLanguages') return <String>['en-IN', 'te-IN'];
    if (call.method == 'isLanguageAvailable') return true;
    return 1;
  });

  // Screenshot rendering must not invoke native audio plugins. These handlers
  // keep recorder/player setup and disposal deterministic in the widget test.
  messenger.setMockMethodCallHandler(
    const MethodChannel('com.llfbandit.record/messages'),
    (call) async {
      switch (call.method) {
        case 'hasPermission':
          return true;
        case 'isRecording':
        case 'isPaused':
          return false;
        case 'getAmplitude':
          return <String, double>{'current': -160.0, 'max': -160.0};
        case 'listInputDevices':
          return <Map<String, dynamic>>[];
        default:
          return null;
      }
    },
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('xyz.luan/audioplayers'),
    (call) async => null,
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (call) async => Directory.systemTemp.path,
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/connectivity'),
    (call) async => call.method == 'check' ? <String>['wifi'] : null,
  );
}

Future<void> _captureScreen(
  WidgetTester tester,
  String filename,
  Widget child, {
  ThemeMode themeMode = ThemeMode.light,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = Size(size.width * 2, size.height * 2);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final repaintKey = GlobalKey();
  final lightTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primaryNavy,
      primary: AppColors.primaryNavy,
      secondary: AppColors.brandEmerald,
      tertiary: AppColors.upiBlue,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: AppColors.surfaceOffWhite,
  );
  final darkTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.dark,
      surface: const Color(0xFF111827),
    ),
    scaffoldBackgroundColor: const Color(0xFF0B1020),
  );

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<LanguageProvider>(
          create: (_) => LanguageProvider(),
        ),
        ChangeNotifierProvider<AppThemeController>(
          create: (_) => AppThemeController(),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: themeMode,
        home: RepaintBoundary(key: repaintKey, child: child),
      ),
    ),
  );

  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));

  final boundary =
      repaintKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final Uint8List? pngBytes = await tester.runAsync<Uint8List?>(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return byteData?.buffer.asUint8List();
  });

  if (pngBytes != null) {
    final dir = Directory(_outDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}\\$filename').writeAsBytesSync(pngBytes);
    // ignore: avoid_print
    print('CAPTURED: $filename (${pngBytes.length} bytes)');
  }
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = true;
  HttpOverrides.global = _MockHttpOverrides();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    _setupMethodChannelMocks();
    await _loadFonts();
    SharedPreferences.setMockInitialValues({
      'auth_token': 'demo-jwt-token',
      'user_id': 7,
      'user_type': 'OWNER',
      'shop_name': 'Sri Lakshmi Super Market',
      'language_code': 'en',
      'has_seen_welcome': false,
      'cached_products': jsonEncode([
        {'id': 1, 'product_name': 'Sona Masoori Rice', 'sku': 'RICE-25', 'current_stock': 8, 'min_stock': 10, 'unit': 'pcs', 'unit_price': 1500, 'category': 'General', 'is_active': true},
        {'id': 2, 'product_name': 'Cow Ghee 500ml', 'sku': 'GHEE-500', 'current_stock': 14, 'min_stock': 5, 'unit': 'pcs', 'unit_price': 340, 'category': 'Dairy', 'is_active': true},
      ]),
    });
  });

  testWidgets('capture all core Retail Mind screens', (tester) async {
    await HttpOverrides.runZoned(() async {
      GoogleFonts.config.allowRuntimeFetching = true;
      await _captureScreen(tester, '01_login.png', const DecentLoginPage());
      await _captureScreen(tester, '14_register.png', const DecentRegisterPage());
      await _captureScreen(tester, '03_guidance.png', UserGuidanceSelectionPage(onContinue: (_, __, ___) async {}));
      await _captureScreen(tester, '04_dashboard_light.png', const DashboardPage());
      await _captureScreen(tester, '05_dashboard_dark.png', const DashboardPage(), themeMode: ThemeMode.dark);
      await _captureScreen(tester, '09_khata.png', const KhataPage());
      await _captureScreen(tester, '10_inventory.png', const InventoryPage());
      await _captureScreen(tester, '12_customer_login.png', const CustomerLoginPage());
      await _captureScreen(
        tester,
        '15_online_store.png',
        OnlineStoreHubView(
          status: OnlineStoreStatus.live,
          stats: const OnlineHubStats(
            pending: 2,
            todayOrders: 9,
            todayPaid: 7,
            todayRevenue: 4820,
            totalOrders: 142,
            totalPaid: 136,
            totalRevenue: 86400,
          ),
          loading: false,
          loadFailed: false,
          onRefresh: () async {},
          onOpenOrders: () {},
          onOpenInventory: () {},
          onOpenSetup: () {},
        ),
      );
      await _captureScreen(tester, '16_purchase_orders.png', const PurchaseOrdersPage());
      await _captureScreen(tester, '17_online_orders.png', const OnlineOrdersTab());
      await _captureScreen(tester, '13_ai_query.png', const AiQueryScreen());
      await _captureScreen(tester, '06_sales_entry.png', const SalesEntryPage());
      await _captureScreen(tester, '07_chatbot_light.png', const ChatbotPage());
      await _captureScreen(tester, '08_chatbot_dark.png', const ChatbotPage(), themeMode: ThemeMode.dark);
      await _captureScreen(
        tester,
        '18_live_ai_banner.png',
        Scaffold(
          backgroundColor: const Color(0xFFF4F7FC),
          body: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                LiveAiDetectionBanner(
                  title: 'AI Listening live in Telugu',
                  subtitle: 'Speak items or question — tap Stop when done',
                  trailingLabel: '04s',
                  isListening: true,
                ),
                SizedBox(height: 14),
                LiveAiDetectionBanner(
                  title: 'AI detecting & translating (English)',
                  subtitle: 'Converting speech and querying your shop data…',
                  isListening: false,
                ),
                SizedBox(height: 14),
                AILoadingIndicator(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
    createHttpClient: (context) =>
        _MockHttpOverrides().createHttpClient(context),
  );
  });
}
