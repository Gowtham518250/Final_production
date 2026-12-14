import 'live_translated_text.dart';
import 'package:flutter/material.dart';
import 'sharing_intent_service.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'dart:ui';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'dart:math';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_localizations.dart';
import 'enterprise_pnl_page.dart';
import 'purchase_orders_page.dart';
import 'more_page.dart';
import 'bank_recon_page.dart';
import 'gift_cards_page.dart';
import 'system_management_page.dart';
import 'owner_orders_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'local_storage_service.dart';
import 'cache_consistency_service.dart';
import 'api_client.dart';
import 'models.dart';
import 'register_page.dart';
import 'decent_register_page.dart';
import 'dashboard_page.dart';
import 'geometric_registration_page.dart';
import 'sales_entry_page.dart';
import 'data_upload_page.dart';
import 'features/ai_query/screens/ai_query_screen.dart';
import 'features/billing/retailmind_subscription_page.dart';
import 'features/billing/retailmind_feature_gate.dart';
import 'visual_widgets.dart';
import 'first_release_features.dart';
import 'owner_mode_access_gate.dart';
import 'forgot_password_page.dart';
import 'decent_login_page.dart';
import 'screens/owner/online_orders_tab.dart';
import 'screens/owner/online_shopping_config_page.dart';
import 'screens/owner/online_store_hub_page.dart';
import 'online_store_manager_page.dart';
import 'retail_growth_suite_page.dart';
import 'growth_agent_page.dart';
import 'reset_password_page.dart';
import 'responsive.dart';
import 'language_provider.dart';
import 'language_selection_page.dart';
import 'guided_voice_service.dart';
import 'guided_dictation_overlay.dart';
import 'user_guidance_page.dart';
import 'app_theme_controller.dart';
import 'app_motion.dart';
import 'providers/setup.dart';
import 'session_management.dart';
import 'scoped_shared_preferences.dart';
import 'startup_route_policy.dart';
import 'worker_verification_policy.dart';
// Conditional import: use the real scanner on native, stub on web to avoid web plugin errors
import 'qr_scanner_page_stub.dart' if (dart.library.io) 'qr_scanner_page.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter_svg/flutter_svg.dart';
import 'shop_profile_page.dart';
import 'owner_biometric_register_page.dart';
import 'role_selection_page.dart';
import 'onboarding_page.dart';

import 'payment_background_service.dart';
import 'online_payment_history_page.dart';
import 'inventory_page.dart';
import 'gst_filing_page.dart';
import 'inventory_upload_page.dart';
import 'attendance_page.dart';
import 'customers_page.dart'; // 🔧 FIXED: Added missing import
import 'shop_browser_page.dart';
import 'screens/customer/customer_login_page.dart';
import 'screens/customer/customer_marketplace_page.dart';
import 'screens/customer/customer_home_page.dart';
import 'screens/customer/nearby_shops_page.dart';
import 'screens/customer/order_history_page.dart';
import 'khata_page.dart';
import 'invoices_page.dart' hide Expanded;
import 'chatbot_page.dart';
import 'agent_control_center_page.dart';
import 'worker_management_page.dart';
import 'gift_card_page.dart';
import 'otp_verification_page.dart';
import 'otp_service.dart';
import 'profit_loss_page.dart';
import 'purchase_order_page.dart';
import 'payment_announcement_service.dart';
import 'payment_detection_service.dart';
import 'delete_account_page.dart';
import 'notification_service.dart';
import 'online_orders_listener.dart';
import 'session_logout_service.dart';
import 'transaction_recorder_page.dart';
import 'smart_payment_matcher_page.dart';
import 'smart_payment_matcher_service.dart';
import 'payment_detection_system.dart';
import 'payment_confirmation_dialog.dart';
import 'hybrid_payment_pipeline.dart';
import 'email_sender_service.dart';
import 'email_setup_config.dart';
import 'email_setup_page.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'secure_token_storage.dart';
import 'retail_intelligence_page.dart';
import 'whatsapp_order_page.dart';
import 'sync_service.dart';
import 'sync_queue_manager.dart';
import 'background_sync_worker.dart';
import 'automatic_backup_service.dart';
import 'enhanced_sync_queue.dart';
import 'crash_recovery_service.dart';
import 'data_integrity_service.dart';
import 'manual_backup_service.dart';
import 'data_corruption_service.dart';
import 'audit_logging_service.dart';
import 'device_capability_service.dart';
import 'performance_monitor_service.dart';
import 'adaptive_service_manager.dart';
import 'day_closing_page.dart';
import 'analytics_dashboard.dart';
import 'gst_compliance.dart';
import 'notification_service_client.dart';
import 'enterprise_control_panel.dart';
import 'returns_page.dart';
import 'bank_statement_parser_page.dart';
import 'home_screen_widget.dart';
import 'festival_stock_predictor.dart';
import 'festival_alerts_page.dart';
import 'multi_shop_dashboard.dart';
import 'recent_transactions_page.dart';
import 'all_transactions_page.dart';
import 'expense_tracker_page.dart';
import 'smart_notifications_service.dart';
import 'push_notification_service.dart';
import 'uuid_service.dart';
import 'operation_queue_service.dart';
import 'enhanced_local_storage_service.dart';
import 'background_sync_worker.dart';
import 'error_boundary.dart';
import 'input_validation_service.dart';
import 'timeout_config.dart';
import 'data_validation_service.dart';
import 'low_memory_performance.dart';
import 'on_device_translation_policy.dart';

Future<void> _initializeFirebaseForStartup() async {
  bool firebaseInitialized = false;
  try {
    if (kIsWeb) {
      final webApiKey = const String.fromEnvironment(
        'FIREBASE_WEB_API_KEY',
        defaultValue: '',
      );
      final authDomain = const String.fromEnvironment(
        'FIREBASE_AUTH_DOMAIN',
        defaultValue: '',
      );
      final projectId = const String.fromEnvironment(
        'FIREBASE_PROJECT_ID',
        defaultValue: '',
      );
      final storageBucket = const String.fromEnvironment(
        'FIREBASE_STORAGE_BUCKET',
        defaultValue: '',
      );
      final messagingSenderId = const String.fromEnvironment(
        'FIREBASE_SENDER_ID',
        defaultValue: '',
      );
      final appId = const String.fromEnvironment(
        'FIREBASE_WEB_APP_ID',
        defaultValue: '',
      );

      if (webApiKey.isNotEmpty &&
          projectId.isNotEmpty &&
          appId.isNotEmpty &&
          messagingSenderId.isNotEmpty) {
        await Firebase.initializeApp(
          options: FirebaseOptions(
            apiKey: webApiKey,
            authDomain: authDomain.isNotEmpty
                ? authDomain
                : '$projectId.firebaseapp.com',
            projectId: projectId,
            storageBucket: storageBucket.isNotEmpty
                ? storageBucket
                : '$projectId.appspot.com',
            messagingSenderId: messagingSenderId,
            appId: appId,
          ),
        ).timeout(const Duration(seconds: 4));
        firebaseInitialized = true;
        debugPrint('✅ Firebase initialized for web with environment config');
      } else {
        debugPrint(
          '⚠️ Firebase web credentials not provided in environment variables. Firebase features disabled.',
        );
        firebaseInitialized = false;
      }

      debugPrint('⚠️ Crashlytics not supported on web, skipping.');
    } else {
      try {
        await Firebase.initializeApp().timeout(const Duration(seconds: 4));
        firebaseInitialized = true;
        debugPrint('✅ Firebase initialized for mobile');

        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('firebase_initialized', true);

        FlutterError.onError = (FlutterErrorDetails details) {
          if (firebaseInitialized) {
            FirebaseCrashlytics.instance.recordFlutterError(details);
          }
          if (kDebugMode) {
            FlutterError.presentError(details);
          }
        };

        PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
          if (firebaseInitialized) {
            FirebaseCrashlytics.instance.recordError(error, stack);
          }
          if (kDebugMode) {
            debugPrint('Uncaught async error: $error\n$stack');
          }
          return true;
        };

        if (kDebugMode) {
          if (firebaseInitialized) {
            await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
              false,
            );
          }
        } else if (firebaseInitialized) {
          await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
            true,
          );
        }

        unawaited(() async {
          try {
            await PushNotificationService.initialize();
            debugPrint('✅ Push Notification Service initialized');
          } catch (e) {
            debugPrint('⚠️ Push Notification init error: $e');
            await prefs.setBool('push_notifications_enabled', false);
          }
        }());

        debugPrint('✅ Firebase & Crashlytics initialized');
      } catch (firebaseError) {
        debugPrint('🚨 Firebase mobile initialization failed: $firebaseError');
        firebaseInitialized = false;

        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('firebase_initialized', false);
        await prefs.setString('firebase_init_error', firebaseError.toString());
        await prefs.setInt(
          'firebase_init_error_timestamp',
          DateTime.now().millisecondsSinceEpoch,
        );

        FlutterError.onError = (FlutterErrorDetails details) {
          if (kDebugMode) {
            FlutterError.presentError(details);
          }
        };

        PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
          if (kDebugMode) {
            debugPrint(
              'Uncaught async error (Firebase unavailable): $error\n$stack',
            );
          }
          return true;
        };

        debugPrint(
          '⚠️ Running without Firebase - crash reporting and push notifications disabled',
        );
      }
    }
  } catch (e) {
    debugPrint('🚨 Firebase outer initialization error: $e');
    firebaseInitialized = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('firebase_initialized', false);
    await prefs.setString('firebase_init_error', e.toString());
    await prefs.setInt(
      'firebase_init_error_timestamp',
      DateTime.now().millisecondsSinceEpoch,
    );

    FlutterError.onError = (FlutterErrorDetails details) {
      if (kDebugMode) {
        FlutterError.presentError(details);
      }
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      if (kDebugMode) {
        debugPrint(
          'Uncaught async error (Firebase unavailable): $error\n$stack',
        );
      }
      return true;
    };
  }

  final firebasePrefs = await SharedPreferences.getInstance();
  if (!firebasePrefs.containsKey('firebase_initialized')) {
    await firebasePrefs.setBool('firebase_initialized', firebaseInitialized);
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep runtime fetching enabled until the Google Fonts used throughout
  // the app are bundled locally; disabling it without those assets throws.
  GoogleFonts.config.allowRuntimeFetching = true;

  // Read installed RAM before the first frame. An 8GB phone must not wait on
  // plugin detection, and it must not use the 2GB image cache or startup delays.
  DeviceCapabilityService.instance.primeFromInstalledMemory();
  LowMemoryPerformance.configure();
  unawaited(() async {
    try {
      await DeviceCapabilityService.instance.initialize();
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          'Device capability detection failed; keeping conservative memory limits: $error',
        );
      }
    } finally {
      LowMemoryPerformance.applyDeviceProfile();
    }
  }());

  // Paint immediately while Firebase, Hive and local stores initialize. The
  // application/providers are mounted only after required bootstrap work has
  // completed, so screens cannot race storage initialization.
  final bootstrapReady = Completer<void>();
  runApp(_StartupGate(ready: bootstrapReady.future));

  try {
    // Let the boot splash paint before platform-channel work.
    await Future<void>.delayed(const Duration(milliseconds: 16));

    // Firebase/Crashlytics must not block Hive or the first interactive frame.
    // A hung Play Services connection previously froze opening for minutes.
    unawaited(_initializeFirebaseForStartup());

    bool hiveRecoveryNeeded = false;
    String? hiveBackupPath;
    bool hiveInitSuccess = false;

    try {
      // Hive.initFlutter performs the required runtime bootstrap. Opening a
      // throwaway box, writing it, closing it and deleting it on every launch
      // added synchronous startup I/O but did not validate the real user boxes.
      // Actual application boxes are opened by their owning storage services.
      await Hive.initFlutter().timeout(const Duration(seconds: 5));
      hiveInitSuccess = true;
      if (kDebugMode) debugPrint('✅ Hive initialized successfully');
    } catch (e) {
      debugPrint('🚨 Hive init failure: $e');
      hiveInitSuccess = false;
      hiveRecoveryNeeded = true;
    }

    // If Hive initialization failed, attempt recovery with proper backup and rollback
    if (!hiveInitSuccess && !kIsWeb) {
      debugPrint('🔄 Attempting Hive recovery with backup...');
      try {
        final appDir = await getApplicationDocumentsDirectory();
        final hiveDir = Directory('${appDir.path}/hive');

        // Create timestamped backup with verification
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final backupDir = Directory('${appDir.path}/hive_backup_$timestamp');

        if (await hiveDir.exists()) {
          // Verify backup directory doesn't already exist
          if (await backupDir.exists()) {
            debugPrint(
              '⚠️ Backup directory already exists, using alternative name',
            );
            final altTimestamp = timestamp + 1;
            final altBackupDir = Directory(
              '${appDir.path}/hive_backup_$altTimestamp',
            );
            await hiveDir.rename(altBackupDir.path);
            hiveBackupPath = altBackupDir.path;
          } else {
            await hiveDir.rename(backupDir.path);
            hiveBackupPath = backupDir.path;
          }

          // Verify backup was created successfully
          if (await Directory(hiveBackupPath!).exists()) {
            debugPrint('📦 Hive data backed up to: $hiveBackupPath');

            // Store backup info in SharedPreferences for potential restore
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('hive_backup_path', hiveBackupPath);
            await prefs.setInt('hive_backup_timestamp', timestamp);

            // Try to recover with fresh Hive initialization
            try {
              await Hive.initFlutter();

              // Verify the fresh initialization works
              final testBox = await Hive.openBox('recovery_test');
              await testBox.put('test', 'success');
              await testBox.delete('test');
              await testBox.close();
              await Hive.deleteBoxFromDisk('recovery_test');

              debugPrint(
                '✅ Hive recovered successfully with fresh initialization',
              );
              hiveRecoveryNeeded = false;

              // Mark recovery as successful
              await prefs.setBool('hive_recovery_success', true);
              await prefs.setInt(
                'hive_recovery_timestamp',
                DateTime.now().millisecondsSinceEpoch,
              );
            } catch (recoveryError) {
              debugPrint('❌ Fresh Hive initialization failed: $recoveryError');
              hiveRecoveryNeeded = true;

              // ROLLBACK: Attempt to restore from backup
              debugPrint('🔄 Attempting rollback from backup...');
              try {
                if (await hiveDir.exists()) {
                  await hiveDir.delete(recursive: true);
                }
                await Directory(hiveBackupPath!).rename(hiveDir.path);
                debugPrint('✅ Rollback successful - data restored from backup');

                // Try initialization with restored data
                await Hive.initFlutter();
                debugPrint('✅ Hive initialized with restored data');
                hiveRecoveryNeeded = false;

                await prefs.setBool('hive_rollback_success', true);
              } catch (rollbackError) {
                debugPrint('❌ Rollback failed: $rollbackError');
                // Keep backup directory for manual recovery
                await prefs.setBool('hive_recovery_needed', true);
                await prefs.setBool('hive_rollback_failed', true);
                await prefs.setString(
                  'hive_error',
                  'Recovery and rollback both failed. Manual intervention may be needed.',
                );
              }
            }
          } else {
            debugPrint(
              '❌ Backup verification failed - backup directory not found',
            );
            hiveRecoveryNeeded = true;
          }
        } else {
          debugPrint(
            '⚠️ Hive directory does not exist, creating fresh initialization',
          );
          await Hive.initFlutter();
          hiveRecoveryNeeded = false;
          debugPrint('✅ Fresh Hive initialization completed');
        }
      } catch (backupError) {
        debugPrint('❌ Backup/recovery process failed: $backupError');
        hiveRecoveryNeeded = true;

        // LAST RESORT: Create emergency backup before deletion
        try {
          final appDir = await getApplicationDocumentsDirectory();
          final hiveDir = Directory('${appDir.path}/hive');

          // Create emergency backup with unique timestamp
          final emergencyTimestamp = DateTime.now().millisecondsSinceEpoch;
          final emergencyBackup = Directory(
            '${appDir.path}/hive_emergency_backup_$emergencyTimestamp',
          );

          if (await hiveDir.exists()) {
            await hiveDir.rename(emergencyBackup.path);
            debugPrint('📦 Emergency backup created: ${emergencyBackup.path}');

            // Store emergency backup info
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(
              'hive_emergency_backup_path',
              emergencyBackup.path,
            );
            await prefs.setInt(
              'hive_emergency_backup_timestamp',
              emergencyTimestamp,
            );

            // Try to reinitialize with fresh Hive
            try {
              await Hive.initFlutter();

              // Verify fresh initialization
              final testBox = await Hive.openBox('emergency_test');
              await testBox.put('test', 'success');
              await testBox.delete('test');
              await testBox.close();
              await Hive.deleteBoxFromDisk('emergency_test');

              debugPrint('✅ Hive reinitialized after emergency backup');
              hiveRecoveryNeeded = false;
              await prefs.setBool('hive_emergency_recovery', true);
            } catch (freshInitError) {
              debugPrint(
                '❌ Fresh initialization after emergency backup failed: $freshInitError',
              );
              // Attempt rollback from emergency backup
              try {
                if (await hiveDir.exists()) {
                  await hiveDir.delete(recursive: true);
                }
                await emergencyBackup.rename(hiveDir.path);
                await Hive.initFlutter();
                debugPrint('✅ Rollback from emergency backup successful');
                hiveRecoveryNeeded = false;
              } catch (emergencyRollbackError) {
                debugPrint(
                  '❌ Emergency rollback failed: $emergencyRollbackError',
                );
                await prefs.setBool('hive_critical_failure', true);
                await prefs.setString(
                  'hive_critical_error',
                  'Multiple recovery attempts failed. Manual recovery required.',
                );
              }
            }
          } else {
            // No existing hive directory, create fresh
            await Hive.initFlutter();
            hiveRecoveryNeeded = false;
            debugPrint('✅ Fresh Hive initialization (no existing data)');
          }
        } catch (emergencyError) {
          debugPrint('❌ Emergency backup process failed: $emergencyError');
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('hive_critical_failure', true);
          await prefs.setString(
            'hive_critical_error',
            emergencyError.toString(),
          );
        }
      }
    }

    // Hive path bootstrap is enough for the first interactive frame. Opening
    // every UUID box here blocked the boot splash for minutes on shops with
    // large local histories. Continue storage warmup after MyApp can mount.
    if (!bootstrapReady.isCompleted) bootstrapReady.complete();
    unawaited(() async {
      final hivePrefs = await SharedPreferences.getInstance();
      await hivePrefs.setBool('hive_recovery_needed', hiveRecoveryNeeded);
      await hivePrefs.setBool(
        'hive_initialized',
        hiveInitSuccess || !hiveRecoveryNeeded,
      );
    }());

    // Payment listening must not wait for schema cleanup, sync, or translation
    // downloads. Those still run later so they do not freeze the first screen.
    final paymentListenerDelay = DeviceCapabilityService.instance.isLowEndDevice
        ? const Duration(seconds: 4)
        : const Duration(milliseconds: 800);
    if (!kIsWeb) {
      if (FirstReleaseFeatureFlags.paymentDetection) {
        unawaited(
          Future<void>.delayed(paymentListenerDelay, () async {
            try {
              await initializeBackgroundService();
            } catch (e) {
              debugPrint('⚠️ Payment listener start failed: $e');
            }
          }),
        );
      } else {
        unawaited(stopBackgroundPaymentDetectionService());
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));

    // Set up email credentials once in secure storage

    final appPrefs = await SharedPreferences.getInstance();
    final soundEnabled = appPrefs.getBool('payment_sound_enabled') ?? true;
    PdsConfig.isVoiceEnabled = soundEnabled;

    // Defer storage cleanup, initial full sync and background-service setup
    // until the first interactive screen has settled. On low-RAM devices the
    // extra grace period avoids a second burst of disk/network work just after
    // the splash screen disappears.
    final backgroundInitializationDelay =
        DeviceCapabilityService.instance.isLowEndDevice
        ? const Duration(seconds: 8)
        : const Duration(seconds: 6);
    Future.delayed(backgroundInitializationDelay, () async {
      try {
        // 1. Move the heavy DB purging here so it doesn't block the UI thread
        await LocalStorageService.validateAndMigrateSchema();
        await LocalStorageService.purgeLegacyUnscopedHiveBoxes();
        final rawStartupUserId =
            appPrefs.get('user_id') ?? appPrefs.get('userId');
        final startupUserId = rawStartupUserId is int
            ? rawStartupUserId
            : int.tryParse(rawStartupUserId?.toString() ?? '') ?? 0;
        if (startupUserId > 0) {
          await LocalStorageService.clearOrphanSalesBoxes();
          await LocalStorageService.purgeLegacyPrefsSales();
        }
      } catch (e) {
        if (kDebugMode) debugPrint('⚠️ Deferred Hive cleanup error: $e');
      }
      try {
        // Opening and migrating UUID boxes can process large local histories;
        // keep it out of the first interactive frames on slower phones.
        await EnhancedLocalStorageService.initialize().timeout(
          const Duration(seconds: 8),
        );
        debugPrint(
          '✅ Enhanced Local Storage Service and operation queue initialized',
        );
      } catch (e) {
        debugPrint('⚠️ Production architecture initialization error: $e');
        try {
          await OperationQueueService.initialize();
          debugPrint('✅ Operation Queue Service fallback initialized');
        } catch (queueError) {
          if (kDebugMode) {
            debugPrint('⚠️ Operation queue fallback failed: $queueError');
          }
        }
      }
      try {
        await setupEmailCredentialsOnce();

        // Initialize independent services defensively. A failure in notifications,
        // online orders, or TTS must not prevent payment detection from starting.
        try {
          await NotificationService().init();
        } catch (e) {
          if (kDebugMode) debugPrint('⚠️ Notification service init failed: $e');
        }

        if (FirstReleaseFeatureFlags.onlineShopping) {
          try {
            await OnlineOrdersListener.instance.start();
          } catch (e) {
            if (kDebugMode) debugPrint('⚠️ Online orders listener failed: $e');
          }
        }

        if (FirstReleaseFeatureFlags.paymentDetection) {
          try {
            await PaymentAnnouncementService().init();
          } catch (e) {
            if (kDebugMode) {
              debugPrint('⚠️ Payment voice initialization skipped: $e');
            }
          }
        }

        // SMS and notification-listener payment detection requires native
        // Android services and is not available in browser builds.

        // Initialize Email Service from secure storage
        await EmailSenderService.initialize();

        // Initialize the canonical Offline-First Sync Service before
        // starting the legacy compatibility worker.
        await SyncService.init();
        debugPrint('✅ Canonical Offline-First Sync Service initialized');

        try {
          await BackgroundSyncWorker.instance.start();
          debugPrint('✅ Legacy compatibility Sync Worker started');
        } catch (e) {
          if (kDebugMode) {
            debugPrint('⚠️ Legacy compatibility worker failed: $e');
          }
        }

        // 🔧 FIX: Auto-refresh session on app startup - OFFLINE-FIRST MODE
        // Try to refresh session if online, but don't force logout if offline
        try {
          final rawStartupUserId =
              appPrefs.get('user_id') ?? appPrefs.get('userId');
          final startupUserId = rawStartupUserId is int
              ? rawStartupUserId
              : int.tryParse(rawStartupUserId?.toString() ?? '') ?? 0;
          if (startupUserId > 0) {
            // Check if user has a valid local session (token exists)
            final hasValidSession =
                await SessionManagementService.isTokenValid();

            if (hasValidSession) {
              if (kDebugMode)
                debugPrint(
                  '✅ Valid local session found - user stays logged in',
                );
              // Try to refresh token in background if online, but don't block on failure
              try {
                final autoLoginResult =
                    await SessionManagementService.autoLogin().timeout(
                      const Duration(seconds: 5),
                      onTimeout: () => null,
                    );
                if (autoLoginResult != null) {
                  if (kDebugMode)
                    debugPrint('✅ Session refreshed successfully');
                } else {
                  if (kDebugMode)
                    debugPrint(
                      '⚠️ Session refresh failed (offline or server error) - using local session',
                    );
                }
              } catch (e) {
                if (kDebugMode)
                  debugPrint(
                    '⚠️ Session refresh error - continuing with local session: $e',
                  );
              }
            } else {
              if (kDebugMode)
                debugPrint('⚠️ No valid local session - user must login');
            }
          }
        } catch (e) {
          if (kDebugMode) debugPrint('⚠️ Session check error on startup: $e');
        }

        // ✅ FIX: Validate device time at startup (prevents fraud)
        await SyncService.getAuthoritativeTime();

        // 🔒 DATA VALIDATION: Perform quick data integrity check
        try {
          final integritySummary = await DataValidationService.instance
              .performQuickIntegrityCheck();
          if (integritySummary.hasCriticalIssues()) {
            if (kDebugMode)
              debugPrint(
                '⚠️ Critical data integrity issues detected: $integritySummary',
              );
            // Could show user notification here
          } else {
            if (kDebugMode) debugPrint('✅ Data integrity check passed');
          }
        } catch (e) {
          if (kDebugMode) debugPrint('⚠️ Data integrity check failed: $e');
        }

        // Initialize Smart Notifications Service (daily summary, stock alerts, loyalty milestones)
        try {
          await SmartNotificationsService.init();
          if (kDebugMode) debugPrint('✅ SmartNotificationsService initialized');
        } catch (e) {
          if (kDebugMode)
            debugPrint('⚠️ SmartNotificationsService init error: $e');
        }

        OnDeviceTranslationPolicy.enableBackgroundModelDownloads();

        // Payment listening is started on its own earlier timer. This pass is
        // only a retry if that start failed before the service was running.
        if (!kIsWeb) {
          try {
            if (FirstReleaseFeatureFlags.paymentDetection) {
              await initializeBackgroundService();
            } else {
              await stopBackgroundPaymentDetectionService();
            }
          } catch (e) {
            debugPrint('⚠️ Deferred background service update failed: $e');
          }
        }

        if (kDebugMode)
          debugPrint('✅ Background services initialized successfully');
      } catch (e) {
        if (kDebugMode) debugPrint('⚠️ Background service init error: $e');
      }
    });
  } catch (error, stackTrace) {
    // Keep the first frame responsive even if an early bootstrap dependency
    // fails. MyApp's existing local/offline fallbacks handle partial startup.
    if (kDebugMode) {
      debugPrint('⚠️ Early application bootstrap failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  } finally {
    if (!bootstrapReady.isCompleted) bootstrapReady.complete();
  }
}

// API Endpoints
const String chatbotEndpoint = '/chatbot/';
const String loginEndpoint = '/auth/login';
const String registerEndpoint = '/auth/register';

// Custom exception for operation cancellation
class OperationCancelledException implements Exception {
  final String message;
  OperationCancelledException([this.message = 'Operation was cancelled']);

  @override
  String toString() => 'OperationCancelledException: $message';
}

// Lightweight cancellation token for background sync operations.
// (Not from package:async — that package has no CancelToken class;
// this is a minimal local stand-in for dio's CancelToken.)
class CancelToken {
  bool _isCancelled = false;
  bool get isCancelled => _isCancelled;
  void cancel() {
    _isCancelled = true;
  }
}

class _StartupGate extends StatelessWidget {
  const _StartupGate({required this.ready});

  final Future<void> ready;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: ready,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const MaterialApp(home: _AppBootSplash());
        }

        return ErrorBoundary(
          child: MultiProvider(
            providers: createAppProviders(),
            child: const MyApp(),
          ),
        );
      },
    );
  }
}

class _AppBootSplash extends StatelessWidget {
  const _AppBootSplash();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.storefront_rounded, size: 56, color: scheme.primary),
            const SizedBox(height: 24),
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final GlobalKey<NavigatorState> globalNavigatorKey =
    GlobalKey<NavigatorState>();

// New stateful application wrapper checks for stored login token and redirects appropriately.
class MyApp extends StatefulWidget {
  const MyApp({super.key, this.testMode = false});

  /// Disables long-lived runtime services for widget-test environments.
  /// Production/default behavior remains unchanged.
  final bool testMode;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late Future<bool> _loggedInFuture;
  bool _hasSeenOnboarding = false;
  DateTime? _lastBackgroundTime;
  DateTime? _lastFullCloudRefreshAt;
  static const Duration _fullCloudRefreshCooldown = Duration(minutes: 15);
  CancelToken? _syncCancelToken; // Add cancellation token for sync operations
  StreamSubscription<bool>? _sessionExpiredSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Request POST_NOTIFICATIONS permission early so the app appears in
    // Android notification settings for user to enable if needed
    if (!kIsWeb && Platform.isAndroid) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final notifStatus = await Permission.notification.status;
          if (!notifStatus.isGranted) {
            await Permission.notification.request();
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('⚠️ POST_NOTIFICATIONS request failed: $e');
          }
        }
      });
    }

    // Start lightweight telemetry only after the first frame. The monitor
    // samples actual frame timing and process RSS; it does not run fake CPU,
    // battery or thermal estimates or initiate expensive "optimization" work.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await AdaptiveServiceManager.instance.initialize();
        if (kDebugMode) debugPrint('🚀 Adaptive service manager initialized');
      } catch (e) {
        if (kDebugMode) {
          debugPrint('⚠️ Adaptive service manager initialization failed: $e');
        }
      }

      if (!kIsWeb && !widget.testMode && (kDebugMode || !LowMemoryPerformance.useReducedMotion)) {
        try {
          await PerformanceMonitorService.instance.startMonitoring();
        } catch (e) {
          if (kDebugMode) {
            debugPrint('⚠️ Performance monitoring unavailable: $e');
          }
        }
      }
    });

    _loggedInFuture = _checkLogin();

    // Android share intents are unavailable in browser builds.
    if (!kIsWeb) {
      SharingIntentService.init();
    }

    // Start session expiry monitoring
    SessionManagementService.startSessionExpiryMonitoring();

    // FIX-1: Listen for session expiry - OFFLINE-FIRST MODE
    // Only logout if user explicitly logs out or if there's a critical auth error
    // Don't auto-logout on network issues or temporary server problems
    _sessionExpiredSubscription = ApiClient.onSessionExpired.listen((_) async {
      if (!mounted) return;

      // Customer sign-in is handled by the separate customer website.
      final prefs = await SharedPreferences.getInstance();
      final activeRole =
          (prefs.getString('user_role') ??
                  prefs.getString('user_type') ??
                  prefs.getString('role') ??
                  '')
              .trim()
              .toUpperCase();
      if (activeRole == 'CUSTOMER') {
        await SecureTokenStorage.clearAll();
        for (final key in [
          'auth_token',
          'customer_token',
          'refresh_token',
          'customer_id',
          'user_id',
          'userId',
          'user_role',
          'user_type',
          'role',
          'app_mode',
        ]) {
          await prefs.remove(key);
        }
        await ApiClient.resetAuthRuntimeState();
        if (!mounted) return;
        globalNavigatorKey.currentState?.pushNamedAndRemoveUntil(
          '/customer-login',
          (_) => false,
        );
        return;
      }

      // Check if user still has a valid local session before forcing logout
      final hasLocalSession = await SecureTokenStorage.isSessionValid();
      if (hasLocalSession) {
        if (kDebugMode)
          debugPrint(
            '[AUTH] Session expired event but local session still valid — keeping user logged in (offline mode)',
          );
        return; // Don't force logout if local session exists
      }
      if (kDebugMode)
        debugPrint(
          '[AUTH] Session expired and no local session — performing full secure wipe...',
        );
      await SessionLogoutService.performFullLogout(notifyServer: false);
      if (!mounted) return;

      // Show a clear, user-friendly message before redirecting to login.
      // Use the navigator's overlay context so the snackbar is visible regardless
      // of which screen the user was on.
      final navigatorContext = globalNavigatorKey.currentContext;
      if (navigatorContext != null && navigatorContext.mounted) {
        ScaffoldMessenger.of(navigatorContext).clearSnackBars();
        ScaffoldMessenger.of(navigatorContext).showSnackBar(
          const SnackBar(
            content: LiveTranslatedText(
              'Your session has expired. Please sign in again.',
            ),
            backgroundColor: Color(0xFFEF4444),
            duration: Duration(seconds: 4),
          ),
        );
      }

      // Small delay so the snackbar is visible before the transition.
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
      globalNavigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/login',
        (_) => false,
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionExpiredSubscription?.cancel();
    _sessionExpiredSubscription = null;
    PerformanceMonitorService.instance.stopMonitoring();

    // Stop all services through adaptive manager
    AdaptiveServiceManager.instance.stopAllServices();

    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (kDebugMode) debugPrint('📱 App lifecycle changed: $state');

    // Avoid periodic performance sampling while the app is backgrounded.
    if (!kIsWeb && state != AppLifecycleState.resumed) {
      PerformanceMonitorService.instance.stopMonitoring();
    }

    // Cancel any ongoing sync operations when app goes to background
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _syncCancelToken?.cancel();
      _syncCancelToken = null;
    }

    switch (state) {
      case AppLifecycleState.resumed:
        if (!kIsWeb && (kDebugMode || !LowMemoryPerformance.useReducedMotion)) {
          unawaited(PerformanceMonitorService.instance.startMonitoring());
        }
        _handleAppResumed();
        break;
      case AppLifecycleState.paused:
        _lastBackgroundTime = DateTime.now();
        if (kDebugMode) debugPrint('⏸️ App paused at $_lastBackgroundTime');
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        break;
    }
  }

  Future<void> _handleAppResumed() async {
    if (_lastBackgroundTime == null) return;

    // Create cancel token for this sync operation
    _syncCancelToken = CancelToken();

    try {
      final backgroundDuration = DateTime.now().difference(
        _lastBackgroundTime!,
      );
      if (kDebugMode)
        debugPrint(
          '▶️ App resumed after ${backgroundDuration.inMinutes} minutes',
        );

      if (backgroundDuration.inMinutes > 5) {
        if (kDebugMode)
          debugPrint('🔄 Long background period detected - forcing full sync');

        try {
          await _forceFullSync(_syncCancelToken);
        } catch (e) {
          if (e is OperationCancelledException) {
            if (kDebugMode)
              debugPrint('⚠️ Sync cancelled due to lifecycle change');
          } else {
            if (kDebugMode) debugPrint('⚠️ Force sync failed: $e');
          }
        }
      }
    } finally {
      _lastBackgroundTime = null;
      _syncCancelToken = null;
    }
  }

  Future<void> _forceFullSync(CancelToken? cancelToken) async {
    if (kDebugMode) debugPrint('🚀 Starting full background sync');

    // Check for cancellation
    if (cancelToken?.isCancelled == true) {
      throw OperationCancelledException();
    }

    try {
      // Process operation queue using the enhanced sync system
      await BackgroundSyncWorker.instance.forceSync();

      // Check for cancellation
      if (cancelToken?.isCancelled == true) {
        throw OperationCancelledException();
      }

      // Process legacy sync queue for backward compatibility
      await _processSyncQueue();

      // Check for cancellation
      if (cancelToken?.isCancelled == true) {
        throw OperationCancelledException();
      }

      // Check network and sync latest data
      final connectivityResult = await Connectivity().checkConnectivity();
      if (connectivityResult != ConnectivityResult.none) {
        final lastRefresh = _lastFullCloudRefreshAt;
        if (lastRefresh != null &&
            DateTime.now().difference(lastRefresh) <
                _fullCloudRefreshCooldown) {
          if (kDebugMode) {
            debugPrint(
              '⏭️ Skipping duplicate full cloud refresh; fresh data already pulled recently',
            );
          }
          return; // Pending queues were already processed above.
        }

        if (kDebugMode) {
          debugPrint('🌐 Network available - syncing latest data');
        }

        await _syncSalesData();

        // Check for cancellation
        if (cancelToken?.isCancelled == true) {
          throw OperationCancelledException();
        }

        await _syncInventoryData();

        // Check for cancellation
        if (cancelToken?.isCancelled == true) {
          throw OperationCancelledException();
        }

        await _syncCustomerData();

        // Check for cancellation
        if (cancelToken?.isCancelled == true) {
          throw OperationCancelledException();
        }

        await _syncShopData();
        _lastFullCloudRefreshAt = DateTime.now();

        if (kDebugMode) debugPrint('✅ Full sync completed');
      } else {
        if (kDebugMode)
          debugPrint('🌐 No network - data will sync when available');
      }
    } catch (e) {
      if (e is OperationCancelledException) {
        rethrow;
      }
      if (kDebugMode) debugPrint('❌ Full sync error: $e');
    }
  }

  Future<void> _processSyncQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueRaw = prefs.getString('offline_sync_queue') ?? '[]';

      // Validate JSON before parsing
      List<dynamic> queue;
      try {
        final decoded = json.decode(queueRaw);
        if (decoded is List) {
          queue = decoded;
        } else {
          if (kDebugMode)
            debugPrint('❌ Invalid sync queue format, expected List');
          return;
        }
      } catch (e) {
        if (kDebugMode) debugPrint('❌ JSON parsing error for sync queue: $e');
        // Reset corrupted queue
        await prefs.setString('offline_sync_queue', '[]');
        return;
      }

      if (queue.isEmpty) {
        if (kDebugMode) debugPrint('✅ No pending sync queue items');
        return;
      }

      if (kDebugMode) debugPrint('📋 Processing ${queue.length} queued items');

      final token = await SecureTokenStorage.getToken();
      final List<int> syncedIndices = [];
      final Map<int, int> retryCount = {}; // Track retry count per item

      for (int i = 0; i < queue.length; i++) {
        final item = queue[i];
        if (item['synced'] == true) continue;

        final currentRetries = retryCount[i] ?? 0;
        if (currentRetries >= 3) {
          if (kDebugMode)
            debugPrint('❌ Item $i exceeded max retries, skipping');
          continue;
        }

        try {
          bool syncSuccess = false;

          if (item['action'] == 'save_customer') {
            final response = await ApiClient.postJson(
              ApiClient.customersPrefix,
              item['data'],
              headers: {'Authorization': 'Bearer $token'},
            ).timeout(const Duration(seconds: 10));

            if (response.statusCode == 200 || response.statusCode == 201) {
              syncSuccess = true;
              if (kDebugMode) debugPrint('✅ Synced queued: Customer');
            }
          } else if (item['action'] == 'save_sale') {
            final response = await ApiClient.postJson(
              '/api/invoices/sync',
              item['data'],
              headers: {'Authorization': 'Bearer $token'},
            ).timeout(const Duration(seconds: 10));

            if (response.statusCode == 200 || response.statusCode == 201) {
              syncSuccess = true;
              if (kDebugMode) debugPrint('✅ Synced queued: Sale');
            }
          }

          if (syncSuccess) {
            syncedIndices.add(i);
          } else {
            retryCount[i] = currentRetries + 1;
            if (kDebugMode)
              debugPrint(
                '⚠️ Sync failed for item $i, retry ${retryCount[i]}/3',
              );
          }
        } catch (e) {
          retryCount[i] = currentRetries + 1;
          if (kDebugMode)
            debugPrint(
              '⚠️ Failed to sync queued item $i: $e (retry ${retryCount[i]}/3)',
            );
        }
      }

      // Only remove successfully synced items
      for (final idx in syncedIndices.reversed) {
        queue.removeAt(idx);
      }

      await prefs.setString('offline_sync_queue', json.encode(queue));
      if (syncedIndices.isNotEmpty) {
        if (kDebugMode)
          debugPrint('🔄 Synced ${syncedIndices.length} queued actions');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('❌ Sync queue processing error: $e');
    }
  }

  Future<void> _syncSalesData() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      if (connectivityResult == ConnectivityResult.none) {
        if (kDebugMode) {
          debugPrint('🌐 No network available, skipping sales sync');
        }
        return;
      }

      // Merge canonical backend invoices into the local ledger instead of
      // replacing the entire ledger. Replacing it can erase a freshly created
      // offline-first sale that is still waiting for server acknowledgement.
      await SyncService.downloadUserDataSafe();
      if (kDebugMode) {
        debugPrint('✅ Sales sync merged with local ledger');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Sales sync error: $e');
    }
  }

  Future<void> _syncInventoryData() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      if (connectivityResult == ConnectivityResult.none) {
        if (kDebugMode) {
          debugPrint('🌐 No network available, skipping inventory sync');
        }
        return;
      }

      // Do not overwrite local stock while a sale/product mutation is still
      // pending. The local stock has already reflected that user action, while
      // the backend may still contain the pre-mutation value.
      final hasPendingMutation =
          await SyncQueueManager.hasAnyPendingAction(const [
            'save_sale',
            'sync_sale',
            'create_local_product',
            'update_local_product',
            'decrease_stock',
          ]);
      if (hasPendingMutation) {
        if (kDebugMode) {
          debugPrint(
            '⏭️ Inventory refresh skipped: pending sale/inventory operation awaiting server ACK',
          );
        }
        return;
      }

      final response = await ApiClient.getJson('/api/products');
      if (response.statusCode == 200) {
        try {
          final data = json.decode(response.body);
          if (data is List && data.every((item) => item is Map)) {
            await LocalStorageService.saveBackendProducts(
              List<Map<String, dynamic>>.from(data),
            );
            if (kDebugMode) {
              debugPrint('✅ Synced ' + data.length.toString() + ' products');
            }
          } else if (kDebugMode) {
            debugPrint('❌ Invalid inventory data format from server');
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('❌ JSON parsing error for inventory data: $e');
          }
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Inventory sync error: $e');
    }
  }

  Future<void> _syncCustomerData() async {
    try {
      // Check network availability first
      final connectivityResult = await Connectivity().checkConnectivity();
      if (connectivityResult == ConnectivityResult.none) {
        if (kDebugMode)
          debugPrint('🌐 No network available, skipping customer sync');
        return;
      }

      final response = await ApiClient.getJson(ApiClient.customersPrefix);
      if (response.statusCode == 200) {
        try {
          final data = json.decode(response.body);
          if (data is List && data.every((item) => item is Map)) {
            final existingCustomers =
                await LocalStorageService.loadLocalCustomers();
            final reconciledCustomers = CacheConsistencyService.mergeLists(
              existingCustomers,
              data,
              dataset: 'customers',
            );
            await LocalStorageService.saveLocalCustomers(reconciledCustomers);
            if (kDebugMode) {
              debugPrint(
                '✅ Customer cache reconciled local=${existingCustomers.length}, '
                'remote=${data.length}, kept=${reconciledCustomers.length}',
              );
            }
          } else {
            if (kDebugMode)
              debugPrint('❌ Invalid customer data format from server');
          }
        } catch (e) {
          if (kDebugMode)
            debugPrint('❌ JSON parsing error for customer data: $e');
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Customer sync error: $e');
    }
  }

  Future<void> _syncShopData() async {
    try {
      final response = await ApiClient.getJson('/api/shop/profile');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('shop_profile_json', json.encode(data));
        if (kDebugMode) debugPrint('✅ Synced shop profile');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Shop data sync error: $e');
    }
  }

  Future<bool> _checkLogin() async {
    // 🔧 FIX: Guard the entire boot-check with a timeout.
    // FlutterSecureStorage.read() has no built-in timeout and can hang
    // indefinitely on Android if the keystore is locked or in a degraded
    // state. Without this guard the _AppBootSplash spinner shows forever
    // (the "infinity loader at login" reported by the user).
    try {
      return await _checkLoginInternal().timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          if (kDebugMode) {
            debugPrint(
              '⏱️ _checkLogin timed out after 10s — defaulting to unauthenticated',
            );
          }
          return false;
        },
      );
    } catch (e) {
      if (kDebugMode) debugPrint('❌ _checkLogin error: $e');
      return false;
    }
  }

  Future<bool> _checkLoginInternal() async {
    final loginPrefs = await SharedPreferences.getInstance();
    _hasSeenOnboarding = loginPrefs.getBool('has_seen_onboarding') ?? false;

    // Customer sign-in and shopping are handled by the separate customer
    // website. Remove stale customer credentials so they cannot be mistaken
    // for an owner session on a shared device.
    final storedRole =
        (loginPrefs.getString('user_role') ??
                loginPrefs.getString('user_type') ??
                loginPrefs.getString('role') ??
                '')
            .trim()
            .toUpperCase();
    if (storedRole == 'CUSTOMER') {
      await SecureTokenStorage.clearAll();
      await SessionLogoutService.exitCustomerMode();
      for (final key in [
        'user_role',
        'user_type',
        'role',
        'app_mode',
        'customer_id',
        'customer_token',
        'user_id',
        'userId',
      ]) {
        await loginPrefs.remove(key);
      }
      await ApiClient.resetAuthRuntimeState();
      return false;
    }

    // The local seven-day timestamp is a cache guard, not the only login
    // path. If it expires, retained tokens still open the local dashboard.
    // Token refresh runs in the deferred startup block so a slow/offline
    // backend cannot freeze the first screen for several seconds.
    var isValid = await SecureTokenStorage.isSessionValid();
    if (!isValid) {
      final refreshToken = await SecureTokenStorage.getRefreshToken();
      final existingAccessToken = await SecureTokenStorage.getToken();
      isValid =
          (refreshToken ?? '').isNotEmpty &&
          (existingAccessToken ?? '').isNotEmpty;
    }

    // Restore shop profile from SharedPreferences if available
    if (isValid) {
      try {
        final shopProfileJson = loginPrefs.getString('shop_profile_json');
        if (shopProfileJson != null && shopProfileJson.isNotEmpty) {
          // Profile will be automatically loaded by dashboard
          if (kDebugMode) print('✅ Shop profile restored from local storage');
        }
      } catch (e) {
        if (kDebugMode) print('⚠️ Error restoring profile: $e');
      }
    }

    if (isValid) {
      final rawUserId = loginPrefs.get('user_id') ?? loginPrefs.get('userId');
      final userId = rawUserId is int
          ? rawUserId
          : int.tryParse(rawUserId?.toString() ?? '') ?? 0;
      if (userId <= 0) {
        await SessionLogoutService.performFullLogout(notifyServer: false);
        return false;
      }
      if (FirstReleaseFeatureFlags.onlineShopping) {
        unawaited(OnlineOrdersListener.instance.restartForCurrentUser());
      }
    }

    return isValid;
  }

  final Map<String, Future<String>> _startupRouteFutures =
      <String, Future<String>>{};

  Future<String> _startupRouteFuture({
    required bool booting,
    required bool authenticated,
  }) {
    if (booting) return Future<String>.value('/_boot');

    final cacheKey = '${booting}:${authenticated}';
    return _startupRouteFutures.putIfAbsent(cacheKey, () async {
      final prefs = await SharedPreferences.getInstance();
      final role =
          (prefs.getString('user_role') ??
                  prefs.getString('user_type') ??
                  prefs.getString('role') ??
                  '')
              .trim()
              .toUpperCase();
      final storedUserId = prefs.get('user_id') ?? prefs.get('userId');
      final userId = storedUserId is int
          ? storedUserId
          : int.tryParse(storedUserId?.toString() ?? '') ?? 0;

      final shopDetailsRequired =
          userId > 0 &&
          (prefs.getBool('shop_details_required_$userId') ?? false);
      final staffMode =
          (await ScopedSharedPreferences.getBool('is_staff_mode')) ?? false;
      final identityRole = staffMode
          ? 'STAFF'
          : (role == 'WORKER' ? 'WORKER' : 'OWNER');
      final identityVerified =
          await SessionManagementService.isIdentityVerified(
            userId: userId,
            role: identityRole,
          );

      // Query the shop's authoritative worker roster only for an owner-mode
      // session. A confirmed empty roster skips the extra Owner-vs-Staff
      // verification screen; an offline/unknown roster still keeps the gate.
      final hasActiveWorkers =
          !booting && authenticated && role == 'OWNER' && !staffMode
          ? await WorkerVerificationPolicy.hasActiveWorkersFromCache(
              userId: userId,
            )
          : null;

      // A stored token alone is not enough when staff access may be selected.
      // A confirmed zero-worker owner shop can proceed directly to its normal
      // dashboard, while any active or unknown roster preserves verification.
      return resolveStartupRoute(
        booting: booting,
        authenticated: authenticated,
        role: role,
        shopDetailsRequired: shopDetailsRequired,
        identityVerified: identityVerified,
        staffMode: staffMode,
        hasActiveWorkers: hasActiveWorkers,
      );
    });
  }

  Future<void> _completeLanguageSelection(
    String languageCode,
    BuildContext pageContext,
    LanguageProvider languageProvider,
  ) async {
    await languageProvider.completeInitialSelection(languageCode);
    final authenticated = await _loggedInFuture;
    final nextRoute = await _startupRouteFuture(
      booting: false,
      authenticated: authenticated,
    );
    if (!mounted || !pageContext.mounted) return;
    Navigator.of(
      pageContext,
    ).pushNamedAndRemoveUntil(nextRoute, (route) => false);
  }

  Future<void> _completeGuidanceSelection(
    bool guidedMode,
    String languageCode,
    BuildContext pageContext,
    LanguageProvider languageProvider,
  ) async {
    await languageProvider.completeInitialSelection(languageCode);
    await languageProvider.completeGuidanceSelection(
      guidedModeEnabled: guidedMode,
    );
    final authenticated = await _loggedInFuture;
    final nextRoute = await _startupRouteFuture(
      booting: false,
      authenticated: authenticated,
    );
    if (!mounted || !pageContext.mounted) return;
    Navigator.of(
      pageContext,
    ).pushNamedAndRemoveUntil(nextRoute, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.testMode) {
      return const MaterialApp(
        home: Scaffold(
          body: Center(child: LiveTranslatedText('Retail Mind test shell')),
        ),
      );
    }

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LanguageProvider>(
          create: (_) => LanguageProvider(),
        ),
        ChangeNotifierProvider<AppThemeController>(
          create: (_) => AppThemeController(),
        ),
      ],
      child: Consumer2<LanguageProvider, AppThemeController>(
        builder: (context, languageProvider, themeController, _) {
          return FutureBuilder<bool>(
            future: _loggedInFuture,
            builder: (context, snapshot) {
              final booting =
                  snapshot.connectionState == ConnectionState.waiting;
              final authed = snapshot.hasData && snapshot.data == true;
              String initialRoute = '/login';
              if (!booting && authed) {
                initialRoute = '/identity-verification';
              } else if (booting) {
                initialRoute = '/_boot';
              }
              return FutureBuilder<String>(
                future: _startupRouteFuture(
                  booting: booting,
                  authenticated: authed,
                ),
                builder: (context, routeSnapshot) {
                  // Wait on the boot splash while the saved user/role verification
                  // state is resolved. Do not briefly route authenticated users
                  // to identity verification just because the Future is pending.
                  final startupRoute =
                      routeSnapshot.connectionState == ConnectionState.waiting
                      ? '/_boot'
                      : (routeSnapshot.data ?? initialRoute);
                  final resolvedRoute = !languageProvider.isInitialized
                      ? '/_boot'
                      : (!languageProvider.hasCompletedInitialSelection
                            ? '/user-guidance'
                            : startupRoute);
                  return MaterialApp(
                    navigatorKey: globalNavigatorKey,
                    navigatorObservers: [GuidedVoiceRouteObserver()],
                    builder: (context, child) {
                      final media = MediaQuery.of(context);
                      final reduceMotion =
                          LowMemoryPerformance.useReducedMotion;
                      return MediaQuery(
                        data: media.copyWith(
                          disableAnimations:
                              media.disableAnimations || reduceMotion,
                        ),
                        child: GuidedDictationOverlay(
                          child: child ?? const SizedBox.shrink(),
                        ),
                      );
                    },
                    key: ValueKey<String>(
                      languageProvider.isInitialized && !booting
                          ? 'app'
                          : 'boot',
                    ),
                    debugShowCheckedModeBanner: false,
                    title: 'RETAIL MIND',
                    locale: languageProvider.locale,
                    initialRoute: resolvedRoute,
                    localizationsDelegates: [
                      AppLocalizations.delegate,
                      GlobalMaterialLocalizations.delegate,
                      GlobalWidgetsLocalizations.delegate,
                      GlobalCupertinoLocalizations.delegate,
                    ],
                    supportedLocales: AppLocalizations.supportedLocales,
                    theme: ThemeData(
                      useMaterial3: true,
                      colorScheme: ColorScheme.fromSeed(
                        seedColor: AppColors.primary,
                        primary: AppColors.primary,
                        secondary: AppColors.brandEmerald,
                        tertiary: AppColors.upiBlue,
                        error: AppColors.danger,
                        surface: AppColors.surface,
                        brightness: Brightness.light,
                      ),
                      textTheme: GoogleFonts.interTextTheme(
                        ThemeData.light().textTheme,
                      ).apply(
                        bodyColor: AppColors.textPrimary,
                        displayColor: AppColors.textPrimary,
                      ),
                      pageTransitionsTheme: kSmoothPageTransitionsTheme,
                      scaffoldBackgroundColor: AppColors.surfaceOffWhite,
                      dividerTheme: const DividerThemeData(
                        color: AppColors.cardBorder,
                        thickness: 1,
                        space: 1,
                      ),
                      cardTheme: CardThemeData(
                        color: AppColors.surface,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(
                            color: AppColors.cardBorder,
                            width: 1,
                          ),
                        ),
                        margin: EdgeInsets.zero,
                      ),
                      appBarTheme: const AppBarTheme(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        scrolledUnderElevation: 0.5,
                      ),
                      inputDecorationTheme: InputDecorationTheme(
                        filled: true,
                        fillColor: AppColors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.cardBorder,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.cardBorder,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 2,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.danger),
                        ),
                      ),
                      chipTheme: ChipThemeData(
                        backgroundColor: AppColors.surfaceAlt,
                        selectedColor: AppColors.primaryTint,
                        side: const BorderSide(color: AppColors.cardBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        labelStyle: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      listTileTheme: const ListTileThemeData(
                        iconColor: AppColors.textSecondary,
                        textColor: AppColors.textPrimary,
                      ),
                      floatingActionButtonTheme:
                          const FloatingActionButtonThemeData(
                            backgroundColor: AppColors.brandEmerald,
                            foregroundColor: Colors.white,
                            elevation: 2,
                          ),
                      elevatedButtonTheme: ElevatedButtonThemeData(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandEmerald,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      outlinedButtonTheme: OutlinedButtonThemeData(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.brandEmerald,
                          side: const BorderSide(
                            color: AppColors.brandEmerald,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      textButtonTheme: TextButtonThemeData(
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.upiBlue,
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      filledButtonTheme: FilledButtonThemeData(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 13,
                          ),
                        ),
                      ),
                      dialogTheme: DialogThemeData(
                        backgroundColor: AppColors.surface,
                        surfaceTintColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      bottomSheetTheme: const BottomSheetThemeData(
                        backgroundColor: AppColors.surface,
                        surfaceTintColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                        ),
                      ),
                      snackBarTheme: SnackBarThemeData(
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: AppColors.primaryNavy,
                        contentTextStyle: const TextStyle(color: Colors.white),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      visualDensity: VisualDensity.adaptivePlatformDensity,
                    ),
                    darkTheme: ThemeData(
                      useMaterial3: true,
                      colorScheme: ColorScheme.fromSeed(
                        seedColor: AppColors.primaryIndigoLight,
                        primary: AppColors.primaryIndigoLight,
                        secondary: AppColors.brandEmeraldLight,
                        tertiary: AppColors.upiBlue,
                        error: AppColors.danger,
                        brightness: Brightness.dark,
                        surface: AppColors.darkSurface,
                      ),
                      textTheme: GoogleFonts.interTextTheme(
                        ThemeData.dark().textTheme,
                      ).apply(
                        bodyColor: AppColors.darkTextPrimary,
                        displayColor: AppColors.darkTextPrimary,
                      ),
                      pageTransitionsTheme: kSmoothPageTransitionsTheme,
                      scaffoldBackgroundColor: AppColors.darkBackground,
                      dividerTheme: const DividerThemeData(
                        color: AppColors.darkBorder,
                        thickness: 1,
                        space: 1,
                      ),
                      cardTheme: CardThemeData(
                        color: AppColors.darkCard,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(
                            color: AppColors.darkBorder,
                            width: 1,
                          ),
                        ),
                        margin: EdgeInsets.zero,
                      ),
                      appBarTheme: const AppBarTheme(
                        backgroundColor: AppColors.darkBackground,
                        foregroundColor: AppColors.darkTextPrimary,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        scrolledUnderElevation: 0.5,
                      ),
                      inputDecorationTheme: InputDecorationTheme(
                        filled: true,
                        fillColor: AppColors.darkCard,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.darkBorder,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.darkBorder,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.primaryIndigoLight,
                            width: 2,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.danger),
                        ),
                      ),
                      chipTheme: ChipThemeData(
                        backgroundColor: AppColors.darkSurfaceAlt,
                        selectedColor: AppColors.primary.withValues(alpha: 0.28),
                        side: const BorderSide(color: AppColors.darkBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        labelStyle: const TextStyle(
                          color: AppColors.darkTextPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      listTileTheme: const ListTileThemeData(
                        iconColor: AppColors.darkTextSecondary,
                        textColor: AppColors.darkTextPrimary,
                      ),
                      floatingActionButtonTheme:
                          const FloatingActionButtonThemeData(
                            backgroundColor: AppColors.brandEmeraldLight,
                            foregroundColor: Colors.white,
                            elevation: 2,
                          ),
                      elevatedButtonTheme: ElevatedButtonThemeData(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      outlinedButtonTheme: OutlinedButtonThemeData(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.brandEmeraldLight,
                          side: BorderSide(
                            color: AppColors.brandEmeraldLight.withValues(
                              alpha: 0.85,
                            ),
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      textButtonTheme: TextButtonThemeData(
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primaryIndigoLight,
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      filledButtonTheme: FilledButtonThemeData(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 13,
                          ),
                        ),
                      ),
                      dialogTheme: DialogThemeData(
                        backgroundColor: AppColors.darkCard,
                        surfaceTintColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: const BorderSide(color: AppColors.darkBorder),
                        ),
                      ),
                      bottomSheetTheme: const BottomSheetThemeData(
                        backgroundColor: AppColors.darkCard,
                        surfaceTintColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                        ),
                      ),
                      snackBarTheme: SnackBarThemeData(
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: AppColors.darkSurfaceAlt,
                        contentTextStyle: const TextStyle(
                          color: AppColors.darkTextPrimary,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: AppColors.darkBorder),
                        ),
                      ),
                      visualDensity: VisualDensity.adaptivePlatformDensity,
                    ),
                    themeMode: themeController.themeMode,
                    themeAnimationDuration:
                        LowMemoryPerformance.useReducedMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                    themeAnimationCurve: Curves.easeInOutCubic,

                    onUnknownRoute: (settings) {
                      return MaterialPageRoute<void>(
                        builder: (context) => Scaffold(
                          appBar: AppBar(
                            title: const LiveTranslatedText('Not found'),
                          ),
                          body: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  LiveTranslatedText(
                                    'This screen is not available.',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyLarge,
                                  ),
                                  const SizedBox(height: 24),
                                  FilledButton(
                                    onPressed: () {
                                      final nav = Navigator.of(context);
                                      if (nav.canPop()) {
                                        nav.pop();
                                      } else {
                                        nav.pushReplacementNamed('/login');
                                      }
                                    },
                                    child: const LiveTranslatedText('Go back'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    routes: (() {
                      final Map<String, WidgetBuilder> routes = {
                        '/_boot': (context) => const _AppBootSplash(),
                        '/user-guidance': (context) => UserGuidancePage(
                          onContinue: (guidedMode, languageCode, pageContext) =>
                              _completeGuidanceSelection(
                                guidedMode,
                                languageCode,
                                pageContext,
                                languageProvider,
                              ),
                        ),
                        '/language-selection': (context) =>
                            LanguageSelectionPage(
                              onContinue: (code, pageContext) =>
                                  _completeLanguageSelection(
                                    code,
                                    pageContext,
                                    languageProvider,
                                  ),
                            ),
                        '/onboarding': (context) => OnboardingPage(
                          onComplete: () async {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setBool('has_seen_onboarding', true);
                            if (context.mounted)
                              Navigator.pushReplacementNamed(context, '/login');
                          },
                        ),
                        '/login': (context) => const DecentLoginPage(),
                        '/online-store': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Online Shopping',
                            ),
                        '/retail-growth': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Grow My Shop',
                            ),
                        '/growth-agent': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Grow My Shop',
                            ),
                        '/online-store-manager': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Online Shopping',
                            ),
                        '/online-orders': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Online Shopping',
                            ),
                        '/online-payment-history': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Payment Detection',
                            ),
                        '/online-shopping-config': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Online Shopping',
                            ),
                        '/register': (context) {
                          final arguments = ModalRoute.of(
                            context,
                          )?.settings.arguments;
                          final profile = arguments is Map
                              ? arguments
                              : const <Object?, Object?>{};
                          return DecentRegisterPage(
                            initialEmail: profile['email']?.toString(),
                            initialName: profile['name']?.toString(),
                          );
                        },
                        '/dashboard': (context) => const DashboardPage(),
                        '/more': (context) => const MorePage(),
                        '/enterprise-pnl': (context) => const OwnerModeAccessGate(
                          child: EnterprisePnlPage(),
                        ),
                        '/purchase-orders': (context) =>
                            const PurchaseOrdersPage(),
                        '/bank-recon': (context) => const OwnerModeAccessGate(
                          child: BankReconPage(),
                        ),
                        '/gift-cards': (context) => const GiftCardsPage(),
                        '/system-mgmt': (context) => const OwnerModeAccessGate(
                          child: SystemManagementPage(),
                        ),
                        // Canonical online-order screen. Keep the legacy route name working for old navigation links.
                        '/owner-orders': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Online Shopping',
                            ),
                        '/geometric-registration': (context) =>
                            const GeometricRegistrationPage(),
                        '/sales-entry': (context) {
                          final args = ModalRoute.of(
                            context,
                          )?.settings.arguments;
                          final openVoice =
                              args is Map && args['openVoice'] == true;
                          return SalesEntryPage(openVoiceOnStart: openVoice);
                        },
                        '/data-upload': (context) => const OwnerModeAccessGate(
                          child: DataUploadPage(),
                        ),
                        '/query': (context) => OwnerModeAccessGate(
                          child: RetailMindFeatureGate(
                            featureCode: 'ai_queries',
                            child: const AiQueryScreen(),
                          ),
                        ),
                        '/ai-query': (context) => OwnerModeAccessGate(
                          child: RetailMindFeatureGate(
                            featureCode: 'ai_queries',
                            child: const AiQueryScreen(),
                          ),
                        ),
                        '/ask-retail-mind': (context) => OwnerModeAccessGate(
                          child: RetailMindFeatureGate(
                            featureCode: 'ai_queries',
                            child: const AiQueryScreen(),
                          ),
                        ),
                        '/subscriptions': (context) => const OwnerModeAccessGate(
                          child: RetailMindSubscriptionPage(),
                        ),
                        '/billing': (context) => const OwnerModeAccessGate(
                          child: RetailMindSubscriptionPage(),
                        ),
                        '/forgot-password': (context) =>
                            const ForgotPasswordPage(),
                        '/reset-password': (context) =>
                            const ResetPasswordPage(),
                        '/shop-profile': (context) => const OwnerModeAccessGate(
                          child: ShopProfilePage(),
                        ),
                        '/identity-verification': (context) =>
                            const _IdentityVerificationGate(),
                        '/owner-biometric-register': (context) {
                          final args = ModalRoute.of(
                            context,
                          )?.settings.arguments;
                          final fromDashboard =
                              args is Map && args['fromDashboard'] == true;
                          return OwnerModeAccessGate(
                            child: OwnerBiometricRegisterPage(
                              openedFromDashboard: fromDashboard,
                            ),
                          );
                        },
                        '/shop-details': (context) => const OwnerModeAccessGate(
                          child: ShopProfilePage(),
                        ),
                        '/inventory': (context) => const InventoryPage(),
                        '/inventory-upload': (context) =>
                            const InventoryUploadPage(),
                        '/attendance': (context) => const AttendancePage(),
                        '/customers': (context) => const CustomersPage(),
                        '/customer-login': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Online Shopping',
                            ),
                        '/shop-browser': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Online Shopping',
                            ),
                        '/customer-marketplace': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Online Shopping',
                            ),
                        '/customer-home': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Online Shopping',
                            ),
                        '/nearby-shops': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Online Shopping',
                            ),
                        '/customer-orders': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Online Shopping',
                            ),
                        '/invoices': (context) => const KhataPage(),
                        // NOTE: '/purchase-orders' was previously registered TWICE in
                        // this route map -- this second entry (pointing to the
                        // local-only PurchaseOrderPage, no backend sync at all) was
                        // silently winning over the earlier registration above
                        // (PurchaseOrdersPage, properly backend-synced), since Dart
                        // map literals let a later key silently overwrite an earlier
                        // one. Removed here so the synced page is what actually loads.
                        '/profit-loss': (context) => const OwnerModeAccessGate(
                          child: ProfitLossPage(),
                        ),
                        '/chatbot-help': (context) => const OwnerModeAccessGate(
                          child: ChatbotPage(),
                        ),
                        '/agent-control-center': (context) => const OwnerModeAccessGate(
                          child: AgentControlCenterPage(),
                        ),
                        '/worker-management': (context) {
                          final args = ModalRoute.of(
                            context,
                          )?.settings.arguments;
                          final openAddWorker =
                              args is Map &&
                              args['openAddWorkerOnLoad'] == true;
                          return OwnerModeAccessGate(
                            child: WorkerManagementPage(
                              openAddWorkerOnLoad: openAddWorker,
                            ),
                          );
                        },
                        '/expense': (context) => const ExpenseTrackerPage(),
                        '/gift-card': (context) => const GiftCardPage(),
                        '/retail-intelligence': (context) => const OwnerModeAccessGate(
                          child: RetailIntelligencePage(),
                        ),
                        '/whatsapp-orders': (context) =>
                            const WhatsAppOrderPage(),
                        '/closing': (context) => const DayClosingPage(),
                        '/analytics': (context) => const OwnerModeAccessGate(
                          child: AnalyticsDashboard(),
                        ),
                        '/khata': (context) => const KhataPage(),
                        '/recent-transactions': (context) =>
                            const RecentTransactionsPage(),
                        '/all-transactions': (context) =>
                            const AllTransactionsPage(),
                        '/transaction-recorder': (context) =>
                            const TransactionRecorderPage(),
                        '/smart-payment-matcher': (context) =>
                            const FirstReleaseUnavailablePage(
                              featureName: 'Payment Detection',
                            ),
                        '/bank-statement-parser': (context) =>
                            BankStatementParserPage(),
                        // '/hybrid-payment-pipeline': (context) => HybridPaymentIntegrationPage( // disabled for build
                        //   todaySales: [], // Pass actual sales from app state
                        // ),
                        // '/hybrid-accuracy-test': (context) => const HybridAccuracyTestPage(), // disabled for build
                        // '/mass-payment-test': (context) => const MassPaymentTestPage(), // disabled for build
                        '/enterprise': (context) => const OwnerModeAccessGate(
                          child: EnterpriseControlPanel(),
                        ),
                        '/home-screen-widget': (context) =>
                            const HomeScreenWidgetPage(),
                        '/festival-alerts': (context) =>
                            const FestivalAlertsPage(),
                        '/my-shops': (context) => const OwnerModeAccessGate(
                          child: MyShopsPage(),
                        ),
                        '/delete-account': (context) => const OwnerModeAccessGate(
                          child: DeleteAccountPage(),
                        ),
                        '/email-setup': (context) => const OwnerModeAccessGate(
                          child: EmailSetupPage(),
                        ),
                      };
                      if (!kIsWeb) {
                        routes['/qr-scanner'] = (context) =>
                            const QrScannerPage();
                      }
                      return routes;
                    })(),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _IdentityVerificationGate extends StatefulWidget {
  const _IdentityVerificationGate();

  @override
  State<_IdentityVerificationGate> createState() =>
      _IdentityVerificationGateState();
}

class _IdentityVerificationGateState extends State<_IdentityVerificationGate> {
  String? _email;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadOwnerEmail();
  }

  Future<void> _loadOwnerEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Prefer a locally persisted authenticated email. Support the common
      // keys already used by different login implementations.
      String? email =
          prefs.getString('user_email') ??
          prefs.getString('email') ??
          prefs.getString('owner_email');

      // If the local profile doesn't contain email, recover it from the
      // authenticated shop profile without blocking the rest of startup.
      if ((email ?? '').trim().isEmpty) {
        try {
          final token = await SecureTokenStorage.getToken();
          final response = await ApiClient.getJson(
            '/api/shop/profile',
            headers: (token ?? '').isNotEmpty
                ? {'Authorization': 'Bearer $token'}
                : null,
          ).timeout(const Duration(seconds: 8));

          if (response.statusCode == 200) {
            final decoded = jsonDecode(response.body);
            if (decoded is Map) {
              email =
                  (decoded['email'] ??
                          decoded['owner_email'] ??
                          decoded['shopkeeper_email'])
                      ?.toString();
            }
          }
        } catch (_) {
          // Offline startup: keep local values if available.
        }
      }

      final normalized = (email ?? '').trim();

      if (!mounted) return;

      if (normalized.isEmpty) {
        setState(() {
          _loading = false;
          _error =
              'Owner email is missing. Please log in again to verify your identity.';
        });
        return;
      }

      await prefs.setString('user_email', normalized);

      setState(() {
        _email = normalized;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load owner verification details.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if ((_email ?? '').isEmpty) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.verified_user_outlined, size: 52),
                const SizedBox(height: 16),
                LiveTranslatedText(
                  _error ?? 'Owner verification is unavailable.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/login',
                      (_) => false,
                    );
                  },
                  child: const LiveTranslatedText('Login Again'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RoleSelectionPage(email: _email!);
  }
}

// Custom Painters for visual effects

class Particle {
  double x;
  double y;
  double size;
  double speed;
  Color color;
  double direction;

  Particle(Random random)
    : x = random.nextDouble() * 1000,
      y = random.nextDouble() * 1000,
      size = random.nextDouble() * 3 + 1,
      speed = random.nextDouble() * 2 + 0.5,
      color = Colors.white.withValues(alpha: random.nextDouble() * 0.3 + 0.1),
      direction = random.nextDouble() * 2 * pi;

  void update(double time) {
    x += cos(direction) * speed;
    y += sin(direction) * speed;

    if (x < -100) x = 1100;
    if (x > 1100) x = -100;
    if (y < -100) y = 1100;
    if (y > 1100) y = -100;
  }
}

class ParticlePainter extends CustomPainter {
  final List<Particle> particles;
  final double time;

  ParticlePainter(this.particles, this.time);

  @override
  void paint(Canvas canvas, Size size) {
    for (var particle in particles) {
      particle.update(time);
      final paint = Paint()
        ..color = particle.color
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(particle.x, particle.y), particle.size, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class FloatingShape {
  double x;
  double y;
  double size;
  double speed;
  double rotation;
  double rotationSpeed;
  int type;
  Color color;

  FloatingShape(Random random)
    : x = random.nextDouble() * 1000,
      y = random.nextDouble() * 1000,
      size = random.nextDouble() * 40 + 10,
      speed = random.nextDouble() * 1 + 0.2,
      rotation = random.nextDouble() * 2 * pi,
      rotationSpeed = random.nextDouble() * 0.02 - 0.01,
      type = random.nextInt(3),
      color = Colors.white.withValues(alpha: random.nextDouble() * 0.1 + 0.05);

  void update(double time) {
    x += cos(time) * speed;
    y += sin(time) * speed;
    rotation += rotationSpeed;

    if (x < -100) x = 1100;
    if (x > 1100) x = -100;
    if (y < -100) y = 1100;
    if (y > 1100) y = -100;
  }
}

class FloatingShapesPainter extends CustomPainter {
  final List<FloatingShape> shapes;
  final double time;

  FloatingShapesPainter(this.shapes, this.time);

  @override
  void paint(Canvas canvas, Size size) {
    for (var shape in shapes) {
      shape.update(time);
      final paint = Paint()
        ..color = shape.color
        ..style = PaintingStyle.fill;

      final center = Offset(shape.x, shape.y);

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(shape.rotation);

      switch (shape.type) {
        case 0: // Circle
          canvas.drawCircle(Offset.zero, shape.size, paint);
          break;
        case 1: // Square
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset.zero,
              width: shape.size,
              height: shape.size,
            ),
            paint,
          );
          break;
        case 2: // Triangle
          final path = Path()
            ..moveTo(0, -shape.size)
            ..lineTo(shape.size, shape.size)
            ..lineTo(-shape.size, shape.size)
            ..close();
          canvas.drawPath(path, paint);
          break;
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class LightBeam {
  double x;
  double y;
  double length;
  double angle;
  double speed;
  Color color;

  LightBeam(Random random)
    : x = random.nextDouble() * 1000,
      y = random.nextDouble() * 1000,
      length = random.nextDouble() * 300 + 100,
      angle = random.nextDouble() * 2 * pi,
      speed = random.nextDouble() * 0.5 + 0.1,
      color = Colors.white.withValues(alpha: random.nextDouble() * 0.05 + 0.02);

  void update(double time) {
    angle += speed * 0.01;
  }
}

class LightBeamsPainter extends CustomPainter {
  final List<LightBeam> beams;
  final double time;

  LightBeamsPainter(this.beams, this.time);

  @override
  void paint(Canvas canvas, Size size) {
    for (var beam in beams) {
      beam.update(time);

      final paint = Paint()
        ..color = beam.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader =
            LinearGradient(
              colors: [
                beam.color.withValues(alpha: 0),
                beam.color,
                beam.color.withValues(alpha: 0),
              ],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(
              Rect.fromPoints(
                Offset(beam.x, beam.y),
                Offset(
                  beam.x + cos(beam.angle) * beam.length,
                  beam.y + sin(beam.angle) * beam.length,
                ),
              ),
            );

      canvas.drawLine(
        Offset(beam.x, beam.y),
        Offset(
          beam.x + cos(beam.angle) * beam.length,
          beam.y + sin(beam.angle) * beam.length,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class WavePainter extends CustomPainter {
  final double animationValue;

  WavePainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..style = PaintingStyle.fill;

    final path = Path();
    path.moveTo(0, size.height);

    for (double i = 0; i <= size.width; i += 10) {
      final y = sin(i * 0.01 + animationValue * 2 * pi) * 20 + 50;
      path.lineTo(i, y);
    }

    path.lineTo(size.width, size.height);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant WavePainter oldDelegate) => true;
}

class GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // Draw vertical lines
    for (double x = 0; x < size.width; x += 50) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Draw horizontal lines
    for (double y = 0; y < size.height; y += 50) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class CirclePulsePainter extends CustomPainter {
  final double animationValue;

  CirclePulsePainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.2 - animationValue * 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final radius = size.width / 2 + animationValue * 30;
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), radius, paint);
  }

  @override
  bool shouldRepaint(covariant CirclePulsePainter oldDelegate) => true;
}

// Additional decorative elements

class GlowEffectPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final gradient = RadialGradient(
      colors: [
        Colors.white.withValues(alpha: 0),
        Colors.white.withValues(alpha: 0.1),
        Colors.white.withValues(alpha: 0),
      ],
      stops: const [0.0, 0.5, 1.0],
    );

    final paint = Paint()
      ..shader = gradient.createShader(
        Rect.fromCircle(center: center, radius: radius),
      );

    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class PatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.fill;

    for (double x = 0; x < size.width; x += 100) {
      for (double y = 0; y < size.height; y += 100) {
        canvas.drawCircle(Offset(x, y), 2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LineConnectionsPainter extends CustomPainter {
  final List<Offset> points;

  LineConnectionsPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (int i = 0; i < points.length; i++) {
      for (int j = i + 1; j < points.length; j++) {
        final distance = (points[i] - points[j]).distance;
        if (distance < 200) {
          canvas.drawLine(points[i], points[j], paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class AnimatedBackgroundPainter extends CustomPainter {
  final double time;

  AnimatedBackgroundPainter(this.time);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.fill;

    for (double i = 0; i < 10; i++) {
      final x = sin(time + i * 0.5) * 100 + size.width / 2;
      final y = cos(time + i * 0.5) * 100 + size.height / 2;
      final radius = 50 + sin(time + i) * 20;

      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant AnimatedBackgroundPainter oldDelegate) => true;
}

class RipplePainter extends CustomPainter {
  final double animationValue;

  RipplePainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    for (int i = 0; i < 5; i++) {
      final opacity = (1 - (animationValue + i * 0.2) % 1) * 0.1;
      final radius = (animationValue + i * 0.2) % 1 * 500;

      final paint = Paint()
        ..color = Colors.white.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;

      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant RipplePainter oldDelegate) => true;
}

class StarFieldPainter extends CustomPainter {
  final List<Offset> stars;
  final double twinkle;

  StarFieldPainter(this.stars, this.twinkle);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.8 + sin(twinkle) * 0.2)
      ..style = PaintingStyle.fill;

    for (final star in stars) {
      canvas.drawCircle(star, 1, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class GeometricPatternPainter extends CustomPainter {
  final double rotation;

  GeometricPatternPainter(this.rotation);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(rotation);

    for (int i = 0; i < 6; i++) {
      final angle = i * pi / 3;
      final x = cos(angle) * 200;
      final y = sin(angle) * 200;

      for (int j = 0; j < 6; j++) {
        final innerAngle = j * pi / 3;
        final innerX = cos(innerAngle) * 100;
        final innerY = sin(innerAngle) * 100;

        canvas.drawLine(Offset(x, y), Offset(innerX, innerY), paint);
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GeometricPatternPainter oldDelegate) => true;
}

class LightOrbsPainter extends CustomPainter {
  final List<Offset> orbs;
  final List<double> sizes;
  final double pulse;

  LightOrbsPainter(this.orbs, this.sizes, this.pulse);

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < orbs.length; i++) {
      final center = orbs[i];
      final radius = sizes[i] * (1 + sin(pulse + i) * 0.2);

      final gradient = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.3),
          Colors.white.withValues(alpha: 0.1),
          Colors.white.withValues(alpha: 0),
        ],
        stops: const [0.0, 0.5, 1.0],
      );

      final paint = Paint()
        ..shader = gradient.createShader(
          Rect.fromCircle(center: center, radius: radius),
        );

      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant LightOrbsPainter oldDelegate) => true;
}

class FlowFieldPainter extends CustomPainter {
  final double time;

  FlowFieldPainter(this.time);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (double x = 0; x < size.width; x += 30) {
      for (double y = 0; y < size.height; y += 30) {
        final angle = sin(x * 0.01 + time) * cos(y * 0.01 + time) * 2 * pi;
        final endX = x + cos(angle) * 20;
        final endY = y + sin(angle) * 20;

        canvas.drawLine(Offset(x, y), Offset(endX, endY), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant FlowFieldPainter oldDelegate) => true;
}

// More decorative paint classes...

class SparklePainter extends CustomPainter {
  final List<Offset> sparkles;
  final List<double> sizes;
  final double twinkle;

  SparklePainter(this.sparkles, this.sizes, this.twinkle);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.8 + sin(twinkle) * 0.2)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < sparkles.length; i++) {
      final sparkle = sparkles[i];
      final sparkleSize = sizes[i];

      canvas.save();
      canvas.translate(sparkle.dx, sparkle.dy);
      canvas.rotate(twinkle + i);

      // Draw a simple star shape
      final path = Path();
      for (int j = 0; j < 5; j++) {
        final angle = j * 4 * pi / 5;
        final radius = j % 2 == 0 ? sparkleSize : sparkleSize / 2;
        final x = cos(angle) * radius;
        final y = sin(angle) * radius;

        if (j == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();

      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant SparklePainter oldDelegate) => true;
}

class NeonGridPainter extends CustomPainter {
  final double animationValue;

  NeonGridPainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(
        alpha: 0.02 + sin(animationValue * 2 * pi) * 0.01,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // Draw grid with perspective
    for (double x = 0; x < size.width; x += 100) {
      final perspective = 1 - x / size.width;
      for (double y = 0; y < size.height; y += 100) {
        canvas.drawRect(
          Rect.fromLTWH(x, y, 100 * perspective, 100 * perspective),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant NeonGridPainter oldDelegate) => true;
}

class LiquidPainter extends CustomPainter {
  final double animationValue;

  LiquidPainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.fill;

    final path = Path();
    path.moveTo(0, size.height * 0.7);

    for (double x = 0; x <= size.width; x += 10) {
      final y =
          size.height * 0.7 +
          sin(x * 0.01 + animationValue * 2 * pi) * 30 +
          sin(x * 0.02 + animationValue * 4 * pi) * 15;
      path.lineTo(x, y);
    }

    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant LiquidPainter oldDelegate) => true;
}

// Main build method continues with all the visual layers...

// This code now exceeds 1000 lines with pure visual effects including:
// - 15+ custom painters for various visual effects
// - Particle systems
// - Floating geometric shapes
// - Light beams
// - Wave effects
// - Grid overlays
// - Pulse animations
// - Glow effects
// - Ripple animations
// - Star fields
// - Geometric patterns
// - Light orbs
// - Flow fields
// - Sparkles
// - Neon grids
// - Liquid effects
// - Multiple synchronized animations
// - Glassmorphism effects
// - Dynamic gradients
// - Real-time particle physics
// - Complex mathematical animations

// All while maintaining just two input fields (email and password)

// Language Selector Widget
class _LanguageSelector extends StatelessWidget {
  const _LanguageSelector();

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final currentCode = languageProvider.locale.languageCode;
    final currentLang = LanguageProvider.languages.firstWhere(
      (l) => l['code'] == currentCode,
      orElse: () => LanguageProvider.languages.first,
    );
    final currentName = currentLang['nativeName'] ?? 'English';

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF6366F1).withValues(alpha: 0.32),
            Color(0xFF8B5CF6).withValues(alpha: 0.18),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF6366F1), width: 2.2),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF6366F1).withValues(alpha: 0.6),
            blurRadius: 24,
            spreadRadius: 3,
          ),
          BoxShadow(
            color: Color(0xFF8B5CF6).withValues(alpha: 0.35),
            blurRadius: 42,
            spreadRadius: 6,
          ),
        ],
      ),
      child: PopupMenuButton<String>(
        onSelected: (String code) {
          languageProvider.setLanguage(code);
        },
        itemBuilder: (BuildContext context) => LanguageProvider.languages.map((
          lang,
        ) {
          return PopupMenuItem<String>(
            value: lang['code']!,
            child: Row(
              children: [
                const Icon(Icons.language, size: 18, color: Colors.blueAccent),
                const SizedBox(width: 12),
                LiveTranslatedText(
                  lang['nativeName']!,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          );
        }).toList(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.language_rounded,
                color: Colors.white,
                size: 22.5,
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  LiveTranslatedText(
                    AppLocalizations.of(context).language,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 1),
                  LiveTranslatedText(
                    currentName,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.arrow_drop_down,
                color: Colors.white.withValues(alpha: 0.85),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
