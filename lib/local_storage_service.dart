import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'inventory_stock_helper.dart';
import 'sales_dedup_helper.dart';
import 'cache_consistency_service.dart';
import 'invoice_dedup_helper.dart';
import 'stored_sale.dart';
import 'payment_idempotency_ledger.dart';
import 'invoice_payment_status.dart';
import 'package:synchronized/synchronized.dart';

/// SENIOR ENGINEER REFACTOR: Enterprise Local Storage Service
/// Features: User Isolation, Hive Performance, Auto-recovery, and Zero Data Leakage.
class LocalStorageService {
  static final Lock _paymentWriteLock = Lock();
  static final Lock _salesWriteLock = Lock();

  // Box names are deterministic per authenticated user. Cache the validated
  // name for this process so every storage read does not hit the filesystem
  // and reopen/close the same Hive box just to resolve its name.
  static final Map<String, String> _scopedBoxNameCache = <String, String>{};
  static final Map<String, Future<String>> _scopedBoxNameInFlight =
      <String, Future<String>>{};
  // ✅ FIX: Schema versioning to prevent silent data corruption on app updates
  static const int _schemaVersion = 3;
  static const String _schemaVersionKey = 'schema_version';

  // Hive Box Names
  static const String _salesBoxBase = 'sales_v2';
  static const String _productsBoxBase = 'products_v2';
  static const String _customersBoxBase = 'customers_v2';
  static const String _invoicesBoxBase = 'invoices_v2';
  static const String _purchaseOrdersBoxBase = 'purchase_orders_v2';
  static const String _khataBoxBase = 'khata_v2';
  static const String _idempotencyBoxBase = 'deductions_idempotency_v2';
  static const String _expensesBoxBase = 'expenses_v2';
  static const String _inventoryBoxBase = 'inventory_v2';
  static const String _returnsBoxBase = 'returns_v2';

  static Future<int?> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    final primary = prefs.getInt('user_id');
    final alternate = prefs.getInt('userId');
    final id = primary ?? alternate;

    // 🔒 VALIDATION: Ensure user ID is valid and positive
    if (id != null && id > 0) {
      // Normalize user ID storage
      if (primary == null) {
        await prefs.setInt('user_id', id);
      }
      if (alternate == null) {
        await prefs.setInt('userId', id);
      }
      return id;
    }

    // 🔒 SECURITY: Throw error instead of failing silently for critical operations
    // This prevents data leakage by ensuring operations fail when user is not authenticated
    if (kDebugMode)
      debugPrint(
        '⚠️ Invalid user ID detected: primary=$primary, alternate=$alternate',
      );

    return null; // Return null for non-critical operations that check with _hasValidUserId()
  }

  static bool _legacyValueBelongsToUser(dynamic value, int userId) {
    if (value is Map) {
      for (final key in const ['_user_id', 'user_id', 'owner_user_id']) {
        if (value.containsKey(key)) {
          return int.tryParse(value[key]?.toString() ?? '') == userId;
        }
      }
      if (value.isEmpty) return true;
      return value.values.every(
        (nested) => nested is Map || nested is Iterable
            ? _legacyValueBelongsToUser(nested, userId)
            : false,
      );
    }
    if (value is Iterable) {
      return value.every((nested) => _legacyValueBelongsToUser(nested, userId));
    }
    return false;
  }

  /// ✅ FIX: Call on app startup to check and migrate schema if needed with proper backup and rollback
  static Future<void> validateAndMigrateSchema() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final currentVersion = prefs.getInt(_schemaVersionKey) ?? 0;

      if (currentVersion < _schemaVersion) {
        if (kDebugMode) {
          debugPrint(
            '📊 Schema migration needed: $currentVersion → $_schemaVersion',
          );
        }

        // Create backup before migration
        String? backupPath;
        try {
          backupPath = await _createSchemaBackup(currentVersion);
          if (kDebugMode)
            debugPrint('📦 Schema backup created at: $backupPath');
        } catch (backupError) {
          if (kDebugMode) debugPrint('⚠️ Schema backup failed: $backupError');
          // Continue with migration but log the risk
        }

        // Migration logic for each schema version
        try {
          // Migration from version 0 to 1
          if (currentVersion < 1) {
            await _migrateFromV0ToV1();
            // Update version incrementally for rollback safety
            await prefs.setInt(_schemaVersionKey, 1);
          }

          // Migration from version 1 to 2
          if (currentVersion < 2) {
            await _migrateFromV1ToV2();
            await prefs.setInt(_schemaVersionKey, 2);
          }

          // Migration from version 2 to 3
          if (currentVersion < 3) {
            await _migrateFromV2ToV3();
            await prefs.setInt(_schemaVersionKey, 3);
          }

          // Final update to target schema version
          await prefs.setInt(_schemaVersionKey, _schemaVersion);

          if (kDebugMode) {
            debugPrint('✅ Schema updated to $_schemaVersion');
          }

          // Clean up backup after successful migration
          if (backupPath != null) {
            try {
              await _cleanupSchemaBackup(backupPath);
              if (kDebugMode) debugPrint('🧹 Schema backup cleaned up');
            } catch (cleanupError) {
              if (kDebugMode)
                debugPrint('⚠️ Schema backup cleanup failed: $cleanupError');
            }
          }
        } catch (migrationError) {
          if (kDebugMode)
            debugPrint('❌ Schema migration failed: $migrationError');

          // Attempt rollback from backup
          if (backupPath != null) {
            try {
              await _restoreSchemaBackup(backupPath, currentVersion);
              if (kDebugMode)
                debugPrint('✅ Schema rollback successful from backup');
            } catch (rollbackError) {
              if (kDebugMode)
                debugPrint('❌ Schema rollback failed: $rollbackError');
              // Store critical error for user notification
              await prefs.setBool('schema_migration_critical_failure', true);
              await prefs.setString(
                'schema_migration_error',
                'Migration failed and rollback failed. Manual intervention may be required.',
              );
            }
          }

          // Revert to previous version on failure
          await prefs.setInt(_schemaVersionKey, currentVersion);
          rethrow;
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Schema validation error: $e');
    }
  }

  /// Create a backup of all Hive boxes before schema migration
  static Future<String?> _createSchemaBackup(int currentVersion) async {
    try {
      if (kIsWeb) return null; // Skip backup on web

      final appDir = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final backupDir = Directory(
        '${appDir.path}/hive_schema_backup_v${currentVersion}_$timestamp',
      );

      if (await backupDir.exists()) {
        await backupDir.delete(recursive: true);
      }
      await backupDir.create(recursive: true);

      final hiveDir = Directory('${appDir.path}/hive');
      if (await hiveDir.exists()) {
        // Copy all hive files to backup
        await for (final entity in hiveDir.list(recursive: true)) {
          if (entity is File) {
            final relativePath = entity.path.substring(hiveDir.path.length);
            final backupFile = File('${backupDir.path}$relativePath');
            await backupFile.parent.create(recursive: true);
            await entity.copy(backupFile.path);
          }
        }
      }

      return backupDir.path;
    } catch (e) {
      if (kDebugMode) debugPrint('❌ Schema backup creation failed: $e');
      return null;
    }
  }

  /// Restore from schema backup after failed migration
  static Future<void> _restoreSchemaBackup(
    String backupPath,
    int targetVersion,
  ) async {
    try {
      if (kIsWeb) return;

      final appDir = await getApplicationDocumentsDirectory();
      final hiveDir = Directory('${appDir.path}/hive');
      final backupDir = Directory(backupPath);

      if (!await backupDir.exists()) {
        throw Exception('Backup directory not found: $backupPath');
      }

      // Close all open boxes first
      await closeUserBoxes();

      // If hive directory exists, rename it as a precaution
      if (await hiveDir.exists()) {
        final failedMigrationDir = Directory(
          '${appDir.path}/hive_failed_migration_${DateTime.now().millisecondsSinceEpoch}',
        );
        await hiveDir.rename(failedMigrationDir.path);
      }

      // Recreate hive directory
      await hiveDir.create(recursive: true);

      // Restore files from backup
      await for (final entity in backupDir.list(recursive: true)) {
        if (entity is File) {
          final relativePath = entity.path.substring(backupDir.path.length);
          final restoreFile = File('${hiveDir.path}$relativePath');
          await restoreFile.parent.create(recursive: true);
          await entity.copy(restoreFile.path);
        }
      }

      // Reinitialize Hive
      await Hive.initFlutter();

      if (kDebugMode)
        debugPrint('✅ Schema restored from backup to version $targetVersion');
    } catch (e) {
      if (kDebugMode) debugPrint('❌ Schema restore failed: $e');
      rethrow;
    }
  }

  /// Clean up schema backup after successful migration
  static Future<void> _cleanupSchemaBackup(String backupPath) async {
    try {
      if (kIsWeb) return;

      final backupDir = Directory(backupPath);
      if (await backupDir.exists()) {
        await backupDir.delete(recursive: true);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Schema backup cleanup failed: $e');
    }
  }

  /// Migration from version 0 to 1: Convert from unscoped to user-scoped boxes
  static Future<void> _migrateFromV0ToV1() async {
    if (kDebugMode) debugPrint('🔄 Migrating from v0 to v1...');

    try {
      final userId = await _getUserId();
      if (userId == null || userId == 0) {
        if (kDebugMode)
          debugPrint('⚠️ No valid user ID for v0->v1 migration, skipping');
        return;
      }

      // List of boxes to migrate from unscoped to scoped
      final boxesToMigrate = [
        'sales_v2',
        'products_v2',
        'customers_v2',
        'invoices_v2',
        'purchase_orders_v2',
        'khata_v2',
        'deductions_idempotency_v2',
        'expenses_v2',
        'inventory_v2',
      ];

      for (final boxName in boxesToMigrate) {
        try {
          // Check if unscoped box exists
          if (Hive.isBoxOpen(boxName) || await _boxExists(boxName)) {
            final oldBox = await Hive.openBox(boxName);
            final rawBoxOwner = oldBox.get('_user_id');
            final boxOwner = int.tryParse(rawBoxOwner?.toString() ?? '');
            final recordKeys = oldBox.keys
                .where((key) => key != '_user_id')
                .toList();
            final ownershipVerified = rawBoxOwner != null
                ? boxOwner == userId
                : recordKeys.every(
                    (key) => _legacyValueBelongsToUser(oldBox.get(key), userId),
                  );
            if (!ownershipVerified) {
              if (kDebugMode) {
                debugPrint(
                  '🔒 Retaining unscoped $boxName: legacy ownership cannot be verified for user $userId.',
                );
              }
              await oldBox.close();
              continue;
            }

            final scopedBoxName = '${boxName}_$userId';
            final newBox = await Hive.openBox(scopedBoxName);

            // Migrate only records whose ownership was verified above.
            for (final key in recordKeys) {
              final value = oldBox.get(key);
              await newBox.put(key, value);
            }

            await oldBox.close();
            await newBox.close();

            // Delete old unscoped box after successful migration
            await Hive.deleteBoxFromDisk(boxName);

            if (kDebugMode) debugPrint('✅ Migrated $boxName to $scopedBoxName');
          }
        } catch (e) {
          if (kDebugMode) debugPrint('⚠️ Failed to migrate $boxName: $e');
          // Continue with other boxes even if one fails
        }
      }

      // Clean up legacy SharedPreferences
      await purgeLegacyPrefsSales();

      if (kDebugMode) debugPrint('✅ v0->v1 migration completed');
    } catch (e) {
      if (kDebugMode) debugPrint('❌ v0->v1 migration failed: $e');
      rethrow;
    }
  }

  /// Migration from version 1 to 2: Add data validation and indexing improvements
  static Future<void> _migrateFromV1ToV2() async {
    if (kDebugMode) debugPrint('🔄 Migrating from v1 to v2...');

    try {
      final userId = await _getUserId();
      if (userId == null || userId == 0) {
        if (kDebugMode)
          debugPrint('⚠️ No valid user ID for v1->v2 migration, skipping');
        return;
      }

      // Add validation metadata to sales box
      try {
        final salesBoxName = '${_salesBoxBase}_$userId';
        if (await _boxExists(salesBoxName)) {
          final salesBox = await Hive.openBox(salesBoxName);

          // Add validation flag to existing sales records
          for (final key in salesBox.keys) {
            final saleData = salesBox.get(key);
            if (saleData is Map && !saleData.containsKey('validated')) {
              saleData['validated'] = true;
              saleData['validation_timestamp'] = DateTime.now()
                  .toIso8601String();
              await salesBox.put(key, saleData);
            }
          }

          await salesBox.close();
          if (kDebugMode) debugPrint('✅ Sales box validation metadata added');
        }
      } catch (e) {
        if (kDebugMode) debugPrint('⚠️ Sales box migration failed: $e');
      }

      // Add timestamp metadata to products box
      try {
        final productsBoxName = '${_productsBoxBase}_$userId';
        if (await _boxExists(productsBoxName)) {
          final productsBox = await Hive.openBox(productsBoxName);

          for (final key in productsBox.keys) {
            final productData = productsBox.get(key);
            if (productData is Map &&
                !productData.containsKey('last_updated')) {
              productData['last_updated'] = DateTime.now().toIso8601String();
              await productsBox.put(key, productData);
            }
          }

          await productsBox.close();
          if (kDebugMode) debugPrint('✅ Products box timestamp metadata added');
        }
      } catch (e) {
        if (kDebugMode) debugPrint('⚠️ Products box migration failed: $e');
      }

      if (kDebugMode) debugPrint('✅ v1->v2 migration completed');
    } catch (e) {
      if (kDebugMode) debugPrint('❌ v1->v2 migration failed: $e');
      rethrow;
    }
  }

  /// Migration from version 2 to 3: Add user isolation improvements and security enhancements
  static Future<void> _migrateFromV2ToV3() async {
    if (kDebugMode) debugPrint('🔄 Migrating from v2 to v3...');

    try {
      final userId = await _getUserId();
      if (userId == null || userId == 0) {
        if (kDebugMode)
          debugPrint('⚠️ No valid user ID for v2->v3 migration, skipping');
        return;
      }

      // NOTE: previously called clearOtherUserBoxes() here, which permanently
      // deletes other users' local Hive data (including anything not yet
      // synced to the server). Box names are already scoped per user, so no
      // cleanup of other users' boxes is needed for isolation or migration
      // correctness. See clearOtherUserBoxes() below for details.

      // Add user ID verification to all boxes
      final boxBases = [
        _salesBoxBase,
        _productsBoxBase,
        _customersBoxBase,
        _invoicesBoxBase,
        _purchaseOrdersBoxBase,
        _khataBoxBase,
        _idempotencyBoxBase,
        _expensesBoxBase,
        _inventoryBoxBase,
      ];

      for (final base in boxBases) {
        try {
          final boxName = '${base}_$userId';
          if (await _boxExists(boxName)) {
            final box = await Hive.openBox(boxName);

            // Add user_id metadata to box
            await box.put('_user_id', userId);
            await box.put('_schema_version', 3);
            await box.put(
              '_migration_timestamp',
              DateTime.now().toIso8601String(),
            );

            await box.close();
            if (kDebugMode) debugPrint('✅ User ID metadata added to $boxName');
          }
        } catch (e) {
          if (kDebugMode) debugPrint('⚠️ Failed to add metadata to $base: $e');
        }
      }

      // Purge any remaining legacy unscoped boxes
      await purgeLegacyUnscopedHiveBoxes();

      if (kDebugMode) debugPrint('✅ v2->v3 migration completed');
    } catch (e) {
      if (kDebugMode) debugPrint('❌ v2->v3 migration failed: $e');
      rethrow;
    }
  }

  /// Helper method to check if a box exists on disk
  static Future<bool> _boxExists(String boxName) async {
    try {
      if (kIsWeb) return false;

      final appDir = await getApplicationDocumentsDirectory();
      final hiveDir = Directory('${appDir.path}/hive');
      if (!await hiveDir.exists()) return false;

      // Check for box files (Hive creates .hive files)
      final boxFile = File('${hiveDir.path}/$boxName.hive');
      return await boxFile.exists();
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Error checking box existence: $e');
      return false;
    }
  }

  /// Resolve a Hive box name scoped to the current user.
  /// Never use a shared global sales box — prevents fake/leaked data on new accounts.
  static Future<String> _getScopedBoxName(
    String base, {
    required int userId,
  }) async {
    if (userId <= 0) {
      throw Exception(
        'SECURITY: Cannot store data without authenticated user_id. User ID is null or zero.',
      );
    }

    final cacheKey = '$userId::$base';
    final cached = _scopedBoxNameCache[cacheKey];
    if (cached != null) return cached;

    // Concurrent first reads of the same box must share one resolution. This
    // prevents parallel callers from racing through Hive open/close checks.
    final pending = _scopedBoxNameInFlight[cacheKey];
    if (pending != null) return pending;

    final resolution = _resolveScopedBoxName(base, userId, cacheKey);
    _scopedBoxNameInFlight[cacheKey] = resolution;
    try {
      return await resolution;
    } finally {
      if (identical(_scopedBoxNameInFlight[cacheKey], resolution)) {
        _scopedBoxNameInFlight.remove(cacheKey);
      }
    }
  }

  static Future<String> _resolveScopedBoxName(
    String base,
    int userId,
    String cacheKey,
  ) async {
    final scopedName = '${base}_$userId';

    if (base == scopedName) {
      throw Exception(
        'SECURITY: Box name collision detected. Cannot use unscoped box name as scoped box.',
      );
    }

    // These filesystem checks are needed once per user/box per process, not on
    // every data read. Startup migration already removes legacy global boxes.
    if (await _boxExists(base) && kDebugMode) {
      debugPrint(
        '⚠️ LEGACY BOX CONFLICT: Unscoped Hive box $base exists; using $scopedName.',
      );
    }

    if (await _boxExists(scopedName)) {
      dynamic boxUserId;
      final wasAlreadyOpen = Hive.isBoxOpen(scopedName);
      try {
        // Never close a box owned by another active service. The old code
        // reopened a box that might already be open and then closed it on every
        // storage operation, forcing subsequent callers to reopen it.
        final box = wasAlreadyOpen
            ? Hive.box(scopedName)
            : await Hive.openBox(scopedName);
        boxUserId = box.get('_user_id');
        if (!wasAlreadyOpen) await box.close();
      } catch (e) {
        // Encrypted boxes may not be openable here without their cipher. The
        // scoped name itself remains user-specific; the normal _getBox path
        // opens it with the configured encryption key.
        if (kDebugMode) {
          debugPrint(
            '⚠️ Deferred Hive box ownership probe for $scopedName: $e',
          );
        }
      }

      // Keep ownership mismatch outside the probe try/catch. It must fail
      // closed and must never enter the validated-name cache.
      if (boxUserId != null && boxUserId != userId) {
        throw StateError(
          'SECURITY: Box ownership mismatch for $scopedName. Data isolation violated.',
        );
      }
    }

    _scopedBoxNameCache[cacheKey] = scopedName;
    return scopedName;
  }

  static Future<bool> _hasValidUserId() async {
    final id = await _getUserId();
    return id != null && id > 0;
  }

  /// Close all boxes for the current user to ensure data isolation between accounts.
  static Future<void> closeUserBoxes() async {
    // A logout/account switch invalidates per-session storage name caches.
    _scopedBoxNameCache.clear();
    _scopedBoxNameInFlight.clear();
    try {
      final userId = await _getUserId();
      if (userId == null || userId == 0) {
        if (kDebugMode) debugPrint('⚠️ No user ID found, skipping box closure');
        return;
      }

      final boxBases = [
        _salesBoxBase,
        _productsBoxBase,
        _customersBoxBase,
        _invoicesBoxBase,
        _purchaseOrdersBoxBase,
        _khataBoxBase,
        _idempotencyBoxBase,
        _expensesBoxBase,
        _inventoryBoxBase,
      ];

      for (final base in boxBases) {
        final boxName = '${base}_$userId';
        try {
          if (Hive.isBoxOpen(boxName)) {
            await Hive.box(boxName).close();
            if (kDebugMode) debugPrint('🔒 Closed box: $boxName');
          }
        } catch (e) {
          if (kDebugMode) debugPrint('⚠️ Failed to close box $boxName: $e');
        }
      }

      // 🔒 SECURITY: Also close any legacy unscoped boxes that might be open
      final legacyBoxNames = [
        'sales_v2',
        'products_v2',
        'customers_v2',
        'invoices_v2',
        'purchase_orders_v2',
        'khata_v2',
        'deductions_idempotency_v2',
        'expenses_v2',
        'inventory_v2',
        'sync_queue_v2',
      ];

      for (final legacyName in legacyBoxNames) {
        try {
          if (Hive.isBoxOpen(legacyName)) {
            await Hive.box(legacyName).close();
            if (kDebugMode) debugPrint('🔒 Closed legacy box: $legacyName');
          }
        } catch (e) {
          if (kDebugMode)
            debugPrint('⚠️ Failed to close legacy box $legacyName: $e');
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('❌ Error closing user boxes: $e');
    }
  }

  /// Remove legacy SharedPreferences sales (pre-Hive) that caused cross-account leakage.
  static Future<void> purgeLegacyPrefsSales() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('all_sales');
    if (kDebugMode) debugPrint('🧹 Purged legacy prefs all_sales');
  }

  /// ⚠️ DEPRECATED — DO NOT wire this back into logout, login, or migration.
  ///
  /// This deleted every OTHER user's local Hive boxes (sales, invoices,
  /// customers, inventory, khata) from disk whenever it ran — including
  /// data that hadn't synced to the server yet. On a shared device (e.g. a
  /// shop owner and a cashier both logging into one tablet), that meant
  /// real, unrecoverable data loss for whichever account wasn't currently
  /// active, every time anyone logged out or entered customer mode. The
  /// box-detection logic here was improved (scans actual box names on disk
  /// instead of assuming a small fixed user-ID range), but the underlying
  /// operation — deleting another user's business data — was never safe.
  ///
  /// Data isolation between accounts is already guaranteed without
  /// deletion: every box name is scoped per user (e.g. "sales_v2_$userId"),
  /// and closeUserBoxes() closes the current user's boxes on logout. The
  /// next user who logs in resolves their own scoped names and can never
  /// read or write another user's box.
  ///
  /// If a genuine need arises to wipe another account's local cache (e.g. a
  /// confirmed account-deletion request from that account's own owner),
  /// build a narrowly-scoped, explicitly-confirmed flow for that specific
  /// case — do not restore this as an automatic logout/migration step.
  @Deprecated(
    'Destructive — no longer called from any flow. Read the doc comment before re-adding a call site.',
  )
  static Future<void> clearOtherUserBoxes() async {
    if (kDebugMode) {
      debugPrint(
        '⚠️ clearOtherUserBoxes() called but is now a no-op — see deprecation notice in local_storage_service.dart.',
      );
    }
    return;
  }

  static Future<List<String>> _listUserScopedBoxNames() async {
    try {
      if (kIsWeb) return [];

      final appDir = await getApplicationDocumentsDirectory();
      final hiveDir = Directory('${appDir.path}/hive');
      if (!await hiveDir.exists()) return [];

      final boxNames = <String>{};
      await for (final entity in hiveDir.list()) {
        if (entity is File) {
          final fileName = entity.uri.pathSegments.last;
          if (fileName.endsWith('.hive') || fileName.endsWith('.lock')) {
            final stem = fileName
                .replaceAll('.hive', '')
                .replaceAll('.lock', '');
            if (stem.contains('_')) {
              boxNames.add(stem);
            }
          }
        }
      }
      return boxNames.toList();
    } catch (e) {
      if (kDebugMode)
        debugPrint('⚠️ Failed to list user-scoped Hive boxes: $e');
      return [];
    }
  }

  static String? _boxBaseFromScopedName(String boxName) {
    final parts = boxName.split('_');
    if (parts.length < 2) return null;
    final base = parts.take(parts.length - 1).join('_');
    return base.isEmpty ? null : base;
  }

  static int? _userIdFromScopedBoxName(String boxName) {
    try {
      final parts = boxName.split('_');
      if (parts.length < 2) return null;
      final raw = parts.last;
      return int.tryParse(raw);
    } catch (_) {
      return null;
    }
  }

  /// Delete legacy unscoped Hive boxes (pre user_id isolation).
  static Future<void> purgeLegacyUnscopedHiveBoxes() async {
    const legacy = [
      'sales_v2',
      'products_v2',
      'customers_v2',
      'invoices_v2',
      'purchase_orders_v2',
      'khata_v2',
      'deductions_idempotency_v2',
      'expenses_v2',
      'inventory_v2',
      'sync_queue_v2',
    ];
    for (final name in legacy) {
      try {
        if (!await Hive.boxExists(name)) continue;

        final wasAlreadyOpen = Hive.isBoxOpen(name);
        final box = wasAlreadyOpen ? Hive.box(name) : await Hive.openBox(name);
        if (box.isNotEmpty) {
          if (!wasAlreadyOpen) await box.close();
          if (kDebugMode) {
            debugPrint(
              '🔒 Retaining non-empty legacy Hive box $name until its data can be safely recovered.',
            );
          }
          continue;
        }

        if (wasAlreadyOpen) await box.close();
        await Hive.deleteBoxFromDisk(name);
        if (kDebugMode) debugPrint('🧹 Deleted empty legacy Hive box: $name');
      } catch (e) {
        if (kDebugMode) debugPrint('⚠️ purgeLegacyUnscopedHiveBoxes $name: $e');
      }
    }
  }

  /// Wipe orphan global/unauthenticated sales boxes from older app versions.
  static Future<void> clearOrphanSalesBoxes() async {
    for (final suffix in ['_global', '_unauthenticated']) {
      final name = '${_salesBoxBase}$suffix';
      try {
        if (Hive.isBoxOpen(name)) {
          await Hive.box(name).clear();
          await Hive.box(name).put('all_sales', []);
        } else {
          final box = await Hive.openBox(name);
          await box.put('all_sales', []);
          await box.close();
        }
        if (kDebugMode) debugPrint('🧹 Cleared orphan sales box: ' + name);
      } catch (e) {
        if (kDebugMode) debugPrint('⚠️ clearOrphanSalesBoxes $name: $e');
      }
    }
    await purgeLegacyPrefsSales();
  }

  // =========== CORE BOX MANAGEMENT ===========

  static Future<Box> _getBox(
    String base, {
    bool encrypted = false,
    int? authenticatedUserId,
  }) async {
    // Resolve and validate the current ID once, then use the same identity for
    // both authorization and box-name resolution.
    final userId = authenticatedUserId ?? await _getUserId();
    if (userId == null || userId <= 0) {
      if (kDebugMode) debugPrint('⚠️ _getBox failed — no valid user_id');
      throw Exception(
        'SECURITY: Cannot access storage without authenticated user_id. Please log in first.',
      );
    }

    final name = await _getScopedBoxName(base, userId: userId);
    if (!Hive.isBoxOpen(name)) {
      if (encrypted) {
        const secureStorage = FlutterSecureStorage();
        final encryptionKeyString = await secureStorage.read(key: 'hive_key_');
        if (encryptionKeyString == null) {
          final key = Hive.generateSecureKey();
          await secureStorage.write(
            key: 'hive_key_',
            value: base64UrlEncode(key),
          );
          return await Hive.openBox(name, encryptionCipher: HiveAesCipher(key));
        }
        final encryptionKeyUint8List = base64Url.decode(encryptionKeyString);
        return await Hive.openBox(
          name,
          encryptionCipher: HiveAesCipher(encryptionKeyUint8List),
        );
      }
      return await Hive.openBox(name);
    }
    return Hive.box(name);
  }

  /// Public accessor for the deduction-idempotency box so stock restore can
  /// record its own once-only marker without duplicating box logic.
  static Future<Box> getIdempotencyBoxForRestore() =>
      _getBox(_idempotencyBoxBase);

  // =========== SALES (BUSINESS CRITICAL) ===========

  static Future<void> saveSales(List<dynamic> salesHistory) async {
    await _salesWriteLock.synchronized(() async {
      if (!await _hasValidUserId()) {
        if (kDebugMode) debugPrint('⚠️ saveSales skipped — no logged-in user');
        return;
      }
      final box = await _getBox(_salesBoxBase, encrypted: true);
      final userId = await _getUserId();

      // Callers are responsible for loading/merging the current history when
      // they need an additive update. This method persists exactly the list it
      // receives, avoiding the previous double-merge O(n²) path.
      final dedupedSales = SalesDedupHelper.dedupeBills(salesHistory);
      final typedSales = dedupedSales.map<StoredSale>((sale) {
        return StoredSale.fromJson(Map<String, dynamic>.from(sale));
      }).toList();

      await box.put(
        'all_sales',
        typedSales.map((sale) => sale.toJson()).toList(),
      );
      if (userId != null) {
        await _updateFullHistoryRestoreCounts(
          userId,
          salesCount: typedSales.length,
        );
      }
      if (kDebugMode) {
        debugPrint(
          '💾 [LocalStorage] Replaced sales with ${typedSales.length} deduplicated records for user: $userId',
        );
      }
    });
  }

  /// Adds or updates one sale without deserializing and rebuilding the entire
  /// sales history in Dart. Hive still writes the list value, but this keeps
  /// memory use to one shallow list copy and the sale being saved.
  static Future<void> upsertSaleRecord(
    Map<String, dynamic> sale, {
    required String saleId,
    int maxRecords = 5000,
  }) async {
    await _salesWriteLock.synchronized(() async {
      if (!await _hasValidUserId()) {
        throw StateError('Cannot save a sale without an authenticated user.');
      }
      if (saleId.trim().isEmpty || maxRecords <= 0) {
        throw ArgumentError(
          'A sale ID and positive record limit are required.',
        );
      }

      final userId = await _getUserId();
      if (userId == null || userId <= 0) {
        throw StateError('Cannot save a sale without an authenticated user.');
      }
      final box = await _getBox(
        _salesBoxBase,
        encrypted: true,
        authenticatedUserId: userId,
      );
      final storedRows = box.get('all_sales', defaultValue: const <dynamic>[]);
      if (storedRows is! Iterable) {
        throw StateError('Stored sales history has an invalid format.');
      }

      final updatedRows = List<dynamic>.of(storedRows);
      final existingIndex = updatedRows.indexWhere((raw) {
        if (raw is! Map) return false;
        final existingId =
            (raw['sale_id'] ?? raw['invoice_number'] ?? raw['id'] ?? '')
                .toString();
        return existingId == saleId;
      });

      final Map<String, dynamic> row;
      if (existingIndex >= 0) {
        final existing = Map<String, dynamic>.from(
          updatedRows[existingIndex] as Map,
        );
        row = <String, dynamic>{
          ...existing,
          ...sale,
          'created_at': existing['created_at'] ?? sale['created_at'],
          'sale_timestamp':
              existing['sale_timestamp'] ??
              existing['created_at'] ??
              sale['sale_timestamp'],
          'business_date':
              existing['business_date'] ??
              existing['sale_date'] ??
              existing['invoice_date'] ??
              existing['date'] ??
              sale['business_date'],
          'backend_id': existing['backend_id'],
        };
      } else {
        row = Map<String, dynamic>.from(sale);
      }

      final persistedRow = StoredSale.fromJson(row).toJson();
      if (existingIndex >= 0) {
        updatedRows[existingIndex] = persistedRow;
      } else {
        updatedRows.add(persistedRow);
      }
      if (updatedRows.length > maxRecords) {
        updatedRows.removeRange(0, updatedRows.length - maxRecords);
      }

      await box.put('all_sales', updatedRows);
      await _updateFullHistoryRestoreCounts(
        userId,
        salesCount: updatedRows.length,
      );
    });
  }

  /// Removes a local sale record by saleId (used for atomic rollback if
  /// durable outbox queueing or stock deduction fails during submission).
  static Future<void> removeSaleRecord(String saleId) async {
    final trimmed = saleId.trim();
    if (trimmed.isEmpty) return;
    await _salesWriteLock.synchronized(() async {
      if (!await _hasValidUserId()) return;
      final userId = await _getUserId();
      if (userId == null || userId <= 0) return;
      final box = await _getBox(
        _salesBoxBase,
        encrypted: true,
        authenticatedUserId: userId,
      );
      final storedRows = box.get('all_sales', defaultValue: const <dynamic>[]);
      if (storedRows is! Iterable) return;
      final updatedRows = List<dynamic>.of(storedRows)
        ..removeWhere((raw) {
          if (raw is! Map) return false;
          final existingId =
              (raw['sale_id'] ?? raw['offline_id'] ?? raw['id'] ?? '')
                  .toString()
                  .trim();
          return existingId == trimmed;
        });
      await box.put('all_sales', updatedRows);
      await _updateFullHistoryRestoreCounts(
        userId,
        salesCount: updatedRows.length,
      );
    });
  }

  /// Replace the canonical sales snapshot without content-based collapsing.
  /// Use this only when the caller has already reconciled stable identities.
  static Future<void> replaceSalesCanonical(List<dynamic> salesHistory) async {
    await _salesWriteLock.synchronized(() async {
      if (!await _hasValidUserId()) return;
      final userId = await _getUserId();
      final box = await _getBox(_salesBoxBase, encrypted: true);
      final typedSales = salesHistory.whereType<Map>().map<StoredSale>((sale) {
        return StoredSale.fromJson(Map<String, dynamic>.from(sale));
      }).toList();
      await box.put(
        'all_sales',
        typedSales.map((sale) => sale.toJson()).toList(),
      );
      if (userId != null) {
        await _updateFullHistoryRestoreCounts(
          userId,
          salesCount: typedSales.length,
        );
      }
    });
  }

  static Future<void> _updateFullHistoryRestoreCounts(
    int userId, {
    int? salesCount,
    int? invoiceCount,
  }) async {
    if (userId <= 0 || (salesCount == null && invoiceCount == null)) return;
    final prefs = await SharedPreferences.getInstance();
    final markerKey = 'sales_history_full_restore_v1_$userId';
    if (!(prefs.getBool(markerKey) ?? false)) return;
    if (salesCount != null) {
      await prefs.setInt('${markerKey}_sales_count', salesCount);
    }
    if (invoiceCount != null) {
      await prefs.setInt('${markerKey}_invoice_count', invoiceCount);
    }
  }

  /// Read the persisted sales record count without deserializing the full
  /// history. Used only to validate the one-time cloud-restore marker.
  static Future<int> getSalesCount() async {
    final userId = await _getUserId();
    if (userId == null || userId <= 0) return 0;
    final box = await _getBox(
      _salesBoxBase,
      encrypted: true,
      authenticatedUserId: userId,
    );
    final rows = box.get('all_sales', defaultValue: const <dynamic>[]);
    return rows is Iterable ? rows.length : 0;
  }

  // =========== SALES RETURNS / CREDIT NOTES ==========

  /// Persisted return records. Returns were previously kept only in widget
  /// memory, so they vanished on restart and never reached the backend.
  static Future<List<dynamic>> loadSalesReturns() async {
    if (!await _hasValidUserId()) return [];
    try {
      final box = await _getBox(_returnsBoxBase, encrypted: true);
      final rows = box.get('all_returns', defaultValue: const <dynamic>[]);
      if (rows is! Iterable) return [];
      return rows
          .map((row) => row is Map ? Map<String, dynamic>.from(row) : row)
          .toList();
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ loadSalesReturns failed: $e');
      return [];
    }
  }

  /// Append a return record idempotently by return_id.
  static Future<void> saveSalesReturn(Map<String, dynamic> record) async {
    if (!await _hasValidUserId()) return;
    final returnId = (record['return_id'] ?? '').toString().trim();
    if (returnId.isEmpty) return;
    final box = await _getBox(_returnsBoxBase, encrypted: true);
    final rows = box.get('all_returns', defaultValue: const <dynamic>[]);
    final list = rows is Iterable ? rows.toList() : <dynamic>[];
    final exists = list.any(
      (row) => row is Map && row['return_id']?.toString() == returnId,
    );
    if (exists) return;
    list.add(Map<String, dynamic>.from(record));
    await box.put('all_returns', list);
  }

  /// Read invoice-ledger count without canonicalizing or materializing every
  /// record, so opening Dashboard/Khata does not duplicate large collections.
  static Future<int> getLocalInvoiceCount() async {
    if (!await _hasValidUserId()) return 0;
    final box = await _getBox(_invoicesBoxBase);
    final rows = box.get('manual_invoices', defaultValue: const <dynamic>[]);
    return rows is Iterable ? rows.length : 0;
  }

  static Future<List<dynamic>> loadSales() async {
    // Read the user ID once here rather than validating it and then reading the
    // again just to log the result. _getBox still performs its own access check.
    final userId = await _getUserId();
    if (userId == null || userId <= 0) {
      if (kDebugMode) {
        debugPrint('⚠️ loadSales: no user_id — returning empty (no fake data)');
      }
      return [];
    }

    final box = await _getBox(
      _salesBoxBase,
      encrypted: true,
      authenticatedUserId: userId,
    );
    final sales = box.get('all_sales', defaultValue: const <dynamic>[]);
    if (sales is! Iterable) return [];

    // Iterate the stored list directly. List<dynamic>.from(sales) created an
    // extra full-sized pointer list immediately before this result list, which
    // is avoidable for large histories on memory-constrained devices.
    final typedSales = sales.map((sale) {
      if (sale is StoredSale) return sale.toJson();
      if (sale is Map) return Map<String, dynamic>.from(sale);
      return sale;
    }).toList();

    if (kDebugMode) {
      debugPrint(
        '🔍 [LocalStorage] Loaded ${typedSales.length} sales for USER_ID: $userId',
      );
    }
    return typedSales;
  }

  /// Loads a bounded tail of local sales for autocomplete only. It avoids
  /// materializing a second copy of the shop's entire sales history merely to
  /// seed product-name suggestions when opening Add Sale.
  static Future<List<dynamic>> loadRecentSalesForAutocomplete({
    int limit = 300,
  }) async {
    if (!await _hasValidUserId() || limit <= 0) return [];

    final box = await _getBox(_salesBoxBase, encrypted: true);
    final rawSales = box.get('all_sales', defaultValue: const <dynamic>[]);
    if (rawSales is! List || rawSales.isEmpty) return [];

    final boundedLimit = limit.clamp(1, 1000).toInt();
    final startIndex = (rawSales.length - boundedLimit)
        .clamp(0, rawSales.length)
        .toInt();

    return rawSales
        .skip(startIndex)
        .map((sale) {
          if (sale is StoredSale) return sale.toJson();
          if (sale is Map) return Map<String, dynamic>.from(sale);
          return sale;
        })
        .toList(growable: false);
  }

  static Future<bool> cancelSale(String saleId) async {
    if (!await _hasValidUserId()) return false;
    final box = await _getBox(_salesBoxBase, encrypted: true);
    final List<dynamic> sales = List<dynamic>.from(
      box.get('all_sales', defaultValue: []),
    );

    int index = sales.indexWhere(
      (s) => (s['sale_id'] ?? s['id'] ?? '').toString() == saleId,
    );
    if (index == -1) return false;

    // Mark as cancelled
    final sale = Map<String, dynamic>.from(sales[index]);
    if (sale['status'] == 'CANCELLED') return true; // Already cancelled

    sale['status'] = 'CANCELLED';
    sale['cancelled_at'] = DateTime.now().toIso8601String();
    sales[index] = sale;

    await box.put('all_sales', sales);

    // Release idempotency so it can be re-deducted if re-billed (or just mark as reverted)
    final idemBox = await _getBox(_idempotencyBoxBase);
    await idemBox.delete(saleId);

    return true;
  }

  // =========== PRODUCTS (INVENTORY) ===========

  static Future<void> saveBackendProducts(
    List<Map<String, dynamic>> products,
  ) async {
    if (!await _hasValidUserId()) return;
    final box = await _getBox(_productsBoxBase);
    final normalized = InventoryStockHelper.normalizeProducts(products);
    await box.put('backend_products', normalized);
    if (kDebugMode)
      debugPrint(
        '💾 [LocalStorage] Saved ${normalized.length} backend products',
      );
  }

  static Future<List<Map<String, dynamic>>> loadBackendProducts() async {
    if (!await _hasValidUserId()) return [];
    final box = await _getBox(_productsBoxBase);
    final data = box.get('backend_products', defaultValue: []);
    return InventoryStockHelper.normalizeProducts(List<dynamic>.from(data));
  }

  static Future<void> saveLocalProducts(Map<String, dynamic> products) async {
    if (!await _hasValidUserId()) return;
    final box = await _getBox(_productsBoxBase);
    await box.put('local_products', products);
  }

  static Future<Map<String, dynamic>> loadLocalProducts() async {
    if (!await _hasValidUserId()) return {};
    final box = await _getBox(_productsBoxBase);
    final data = box.get('local_products', defaultValue: {});
    return Map<String, dynamic>.from(data);
  }

  // =========== INVOICES & CUSTOMERS ===========

  static Future<void> saveLocalInvoices(List<dynamic> invoices) async {
    // 🔒 Require a valid user ID to prevent data leakage between accounts.
    if (!await _hasValidUserId()) {
      if (kDebugMode)
        debugPrint('⚠️ saveLocalInvoices failed — no logged-in user');
      throw Exception(
        'SECURITY: Cannot save invoices without authenticated user_id. Please log in first.',
      );
    }

    final box = await _getBox(_invoicesBoxBase);
    final existing = List<dynamic>.from(
      box.get('manual_invoices', defaultValue: []),
    );

    // Merge by connected identity aliases, not only the first non-null ID.
    // One record may say sale_id=SALE_x while another says invoice_number=BILL_x
    // and a bridge record links them via invoice_id=42.
    final dedupedInvoices = InvoiceDedupHelper.canonicalizeInvoices(<dynamic>[
      ...existing,
      ...invoices,
    ]);
    await box.put('manual_invoices', dedupedInvoices);
    final userId = await _getUserId();
    if (userId != null) {
      await _updateFullHistoryRestoreCounts(
        userId,
        invoiceCount: dedupedInvoices.length,
      );
    }

    if (kDebugMode) {
      debugPrint(
        '💾 [LocalStorage] Saved ${dedupedInvoices.length} canonical invoices '
        '(input ${existing.length + invoices.length})',
      );
    }
  }

  static Future<void> replaceLocalInvoices(List<dynamic> invoices) async {
    if (!await _hasValidUserId()) {
      throw Exception(
        'SECURITY: Cannot replace invoices without authenticated user_id. Please log in first.',
      );
    }
    final box = await _getBox(_invoicesBoxBase);
    final canonical = InvoiceDedupHelper.canonicalizeInvoices(invoices);
    await box.put('manual_invoices', canonical);
    final userId = await _getUserId();
    if (userId != null) {
      await _updateFullHistoryRestoreCounts(
        userId,
        invoiceCount: canonical.length,
      );
    }
  }

  static Future<List<dynamic>> loadLocalInvoices() async {
    // 🔒 Require a valid user ID to prevent data leakage between accounts.
    if (!await _hasValidUserId()) {
      if (kDebugMode)
        debugPrint('⚠️ loadLocalInvoices failed — no logged-in user');
      throw Exception(
        'SECURITY: Cannot load invoices without authenticated user_id. Please log in first.',
      );
    }

    final box = await _getBox(_invoicesBoxBase);
    final data = List<dynamic>.from(
      box.get('manual_invoices', defaultValue: []),
    );
    final canonical = InvoiceDedupHelper.canonicalizeInvoices(data);

    // Self-heal legacy duplicate rows as soon as the invoice ledger is read.
    if (canonical.length < data.length) {
      await box.put('manual_invoices', canonical);
      if (kDebugMode) {
        debugPrint(
          '🧹 [LocalStorage] Reconciled ${data.length - canonical.length} '
          'duplicate invoice mirror(s) during load',
        );
      }
    }
    return canonical;
  }

  static Future<void> savePurchaseOrders(List<dynamic> orders) async {
    if (!await _hasValidUserId()) return;
    final box = await _getBox(_purchaseOrdersBoxBase);
    await box.put('purchase_orders', orders);
  }

  static Future<List<dynamic>> loadPurchaseOrders() async {
    if (!await _hasValidUserId()) return [];
    final box = await _getBox(_purchaseOrdersBoxBase);
    final data = box.get('purchase_orders', defaultValue: []);
    return List<dynamic>.from(data);
  }

  static Future<void> saveLocalCustomers(List<dynamic> customers) async {
    if (!await _hasValidUserId()) return;
    final box = await _getBox(_customersBoxBase, encrypted: true);
    await box.put('customers', customers);
  }

  static Future<List<dynamic>> loadLocalCustomers() async {
    if (!await _hasValidUserId()) return [];
    final box = await _getBox(_customersBoxBase, encrypted: true);
    final data = box.get('customers', defaultValue: []);
    return List<dynamic>.from(data);
  }

  // =========== KHATA (CREDIT TRACKING) ===========

  static String _khataDeadlineKey(String customerIdOrPhone) {
    final normalized = customerIdOrPhone.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );
    return 'khata_deadline_$normalized';
  }

  static Future<void> saveKhataDeadline({
    required String customerIdOrPhone,
    required String dueDate,
  }) async {
    if (!await _hasValidUserId()) return;
    final box = await _getBox(_khataBoxBase, encrypted: true);
    await box.put(_khataDeadlineKey(customerIdOrPhone), dueDate);
  }

  static Future<String?> loadKhataDeadline(String customerIdOrPhone) async {
    if (!await _hasValidUserId()) return null;
    final box = await _getBox(_khataBoxBase, encrypted: true);
    final value = box.get(_khataDeadlineKey(customerIdOrPhone));
    return value?.toString();
  }

  /// Reads deadlines for multiple customers using one authenticated Hive-box
  /// lookup. Khata previously opened/validated the box separately for every
  /// customer while building its first screen.
  static Future<Map<String, String>> loadKhataDeadlines(
    Iterable<String> customerIdsOrPhones,
  ) async {
    if (!await _hasValidUserId()) return {};

    final keys = customerIdsOrPhones
        .map((value) => value.trim())
        .where(
          (value) =>
              value.isNotEmpty && value != '0' && value.toLowerCase() != 'null',
        )
        .toSet();
    if (keys.isEmpty) return {};

    final box = await _getBox(_khataBoxBase, encrypted: true);
    final deadlines = <String, String>{};
    for (final customerKey in keys) {
      final value = box.get(_khataDeadlineKey(customerKey))?.toString().trim();
      if (value != null && value.isNotEmpty) {
        deadlines[customerKey] = value;
      }
    }
    return deadlines;
  }

  /// Mirror a server-acknowledged Khata deadline into local invoice rows.
  /// The backend remains authoritative; this keeps the current device's
  /// offline-first invoice history consistent after a successful queue ACK.
  static Future<int> updateLocalInvoiceDueDates({
    String? customerPhone,
    int? customerId,
    required String dueDate,
  }) async {
    if (!await _hasValidUserId()) return 0;
    final phone = (customerPhone ?? '').trim();
    final id = customerId != null && customerId > 0 ? customerId : null;
    if (phone.isEmpty && id == null) return 0;

    final invoices = await loadLocalInvoices();
    var updatedCount = 0;
    for (final raw in invoices) {
      if (raw is! Map) continue;
      final invoice = Map<String, dynamic>.from(raw);

      final invoiceId = int.tryParse(
        (invoice['customer_id'] ?? invoice['customerId'] ?? '').toString(),
      );
      final invoicePhone =
          (invoice['customer_phone'] ??
                  invoice['phone'] ??
                  invoice['mobile'] ??
                  '')
              .toString()
              .trim();

      final matchesCustomer =
          (id != null && invoiceId == id) ||
          (phone.isNotEmpty && invoicePhone == phone);
      if (!matchesCustomer) continue;

      final total =
          double.tryParse(
            (invoice['total_amount'] ?? invoice['total'] ?? 0).toString(),
          ) ??
          0.0;
      final paid =
          double.tryParse(
            (invoice['paid_amount'] ?? invoice['amount_paid'] ?? 0).toString(),
          ) ??
          0.0;
      final paymentStatus = (invoice['payment_status'] ?? '')
          .toString()
          .split('.')
          .last
          .toUpperCase();
      final invoiceStatus = (invoice['status'] ?? '')
          .toString()
          .split('.')
          .last
          .toUpperCase();
      final hasBalance = total - paid > 0.01;
      final isReceivable =
          !{'PAID', 'CANCELLED', 'DRAFT'}.contains(invoiceStatus) &&
          !{'PAID'}.contains(paymentStatus);
      if (!hasBalance || !isReceivable) continue;

      invoice['due_date'] = dueDate;
      invoice['updated_at'] = DateTime.now().toUtc().toIso8601String();
      final index = invoices.indexOf(raw);
      if (index >= 0) invoices[index] = invoice;
      updatedCount++;
    }

    if (updatedCount > 0) {
      await saveLocalInvoices(invoices);
    }
    return updatedCount;
  }

  static Future<void> saveKhataBalances(Map<String, double> balances) async {
    if (!await _hasValidUserId()) return;
    final box = await _getBox(_khataBoxBase, encrypted: true);
    await box.put('balances', balances);
  }

  static Future<Map<String, double>> loadKhataBalances() async {
    if (!await _hasValidUserId()) return {};
    final box = await _getBox(_khataBoxBase, encrypted: true);
    final data = box.get('balances', defaultValue: <String, double>{});
    return Map<String, double>.from(
      data.map((k, v) => MapEntry(k.toString(), (v as num).toDouble())),
    );
  }

  // =========== UNIFIED LEDGER ===========
  // Canonical invoice ledger:
  //   * local manual/borrow invoices are authoritative when present
  //   * cloud-restored sales are promoted to invoice records when no invoice
  //     mirror exists (critical after app-data clearing)
  //   * one stable invoice identity is used to prevent double-counting
  //   * customer balances are derived from invoice outstanding amounts only
  static Future<List<Map<String, dynamic>>> loadUnifiedCustomersLedger() async {
    final sales = await loadSales();
    final invoices = await loadLocalInvoices();
    final customers = await loadLocalCustomers();
    final khataBalances = await loadKhataBalances();

    double amount(dynamic value) {
      if (value is num) return value.toDouble();
      return double.tryParse(value?.toString() ?? '') ?? 0.0;
    }

    String invoiceKey(Map<String, dynamic> row, int index) {
      final tokens = InvoiceDedupHelper.identityTokens(row);
      if (tokens.isNotEmpty) return tokens.first;
      // Without a stable ID it is unsafe to collapse two content-identical
      // real invoices. Keep each anonymous record distinct in memory.
      return '__anonymous_invoice_$index';
    }

    final invoiceOnlyCanonical = InvoiceDedupHelper.canonicalizeInvoices(
      invoices,
    );
    final combinedRows = InvoiceDedupHelper.canonicalizeInvoices(<dynamic>[
      ...invoices,
      ...sales,
    ]);
    final canonical = <String, Map<String, dynamic>>{};

    // Identity lookup replaces the repeated invoice scan for every combined
    // row. Keep original invoice tokens here because a canonical merge can
    // legitimately prefer one alias over another.
    final invoiceTokens = <String>{};
    for (final raw in invoices) {
      if (raw is Map) {
        invoiceTokens.addAll(
          InvoiceDedupHelper.identityTokens(Map<String, dynamic>.from(raw)),
        );
      }
    }

    // Preserve the old "first matching invoice wins" behaviour while making
    // mirror lookup constant-time instead of scanning the whole invoice list.
    final firstInvoiceIndexByToken = <String, int>{};
    for (var i = 0; i < invoiceOnlyCanonical.length; i++) {
      for (final token in InvoiceDedupHelper.identityTokens(
        invoiceOnlyCanonical[i],
      )) {
        firstInvoiceIndexByToken.putIfAbsent(token, () => i);
      }
    }

    bool hasInvoiceMirror(Map<String, dynamic> row) {
      final tokens = InvoiceDedupHelper.identityTokens(row);
      return tokens.any(invoiceTokens.contains);
    }

    for (var index = 0; index < combinedRows.length; index++) {
      final source = combinedRows[index];
      final row = Map<String, dynamic>.from(source);
      final total = amount(
        row['total_amount'] ??
            row['total'] ??
            row['invoice_total'] ??
            row['grand_total'] ??
            row['final_amount'] ??
            row['amount'],
      );
      final reportedPaid = amount(
        row['paid_amount'] ??
            row['amount_paid'] ??
            row['paid'] ??
            row['received_amount'] ??
            ((row['payment_status']?.toString().split('.').last.toUpperCase() ==
                    'PAID')
                ? total
                : 0),
      );
      final paid = reportedPaid.clamp(0.0, total).toDouble();

      final rawItems = row['line_items'] ?? row['items'];
      final List<dynamic> lineItems = rawItems is List
          ? List<dynamic>.from(rawItems)
          : <dynamic>[];
      final mirrorExists = hasInvoiceMirror(row);

      final invoiceNumber =
          row['invoice_number'] ??
          row['number'] ??
          row['sale_id'] ??
          row['offline_id'] ??
          row['invoice_id'] ??
          row['id'];
      row
        ..['invoice_number'] = invoiceNumber
        ..['sale_id'] =
            row['sale_id'] ??
            row['invoice_number'] ??
            row['offline_id'] ??
            row['invoice_id'] ??
            row['id']
        ..['customer_name'] =
            row['customer_name'] ??
            row['name'] ??
            row['customer'] ??
            'Cash Customer'
        ..['customer_phone'] =
            row['customer_phone'] ?? row['phone'] ?? row['mobile'] ?? ''
        ..['total_amount'] = total
        ..['paid_amount'] = paid
        ..['pending_amount'] = (total - paid)
            .clamp(0.0, double.infinity)
            .toDouble()
        ..['payment_status'] = _deriveInvoiceStatus(total, paid)
        ..['line_items'] = lineItems
        ..['items'] = lineItems;

      if (!mirrorExists) {
        row['is_recovered_from_sale'] = true;
      }

      canonical[invoiceKey(row, index)] = row;
    }

    // Repair invoice mirrors and promote sale-only records, preserving aliases
    // and payment state. Repeating this is idempotent: canonical counts/amounts
    // no longer change once the local ledger has been reconciled.
    var needsPersist = combinedRows.length != invoiceOnlyCanonical.length;
    for (final row in combinedRows) {
      final rowTokens = InvoiceDedupHelper.identityTokens(row);
      var mirrorIndex = -1;
      for (final token in rowTokens) {
        final candidateIndex = firstInvoiceIndexByToken[token];
        if (candidateIndex != null &&
            (mirrorIndex < 0 || candidateIndex < mirrorIndex)) {
          mirrorIndex = candidateIndex;
        }
      }
      final Map<String, dynamic>? mirror = mirrorIndex >= 0
          ? invoiceOnlyCanonical[mirrorIndex]
          : null;

      if (mirror == null) {
        if (rowTokens.isNotEmpty) {
          needsPersist = true;
        }
        continue;
      }

      final rowPaid = amount(
        row['paid_amount'] ?? row['amount_paid'] ?? row['paid'] ?? 0,
      );
      final mirrorPaid = amount(
        mirror['paid_amount'] ?? mirror['amount_paid'] ?? mirror['paid'] ?? 0,
      );
      final rowStatus = (row['payment_status'] ?? '')
          .toString()
          .split('.')
          .last
          .toUpperCase();
      final mirrorStatus = (mirror['payment_status'] ?? '')
          .toString()
          .split('.')
          .last
          .toUpperCase();
      if ((rowPaid - mirrorPaid).abs() > 0.009 || rowStatus != mirrorStatus) {
        needsPersist = true;
      }
    }

    if (needsPersist) {
      try {
        await saveLocalInvoices(canonical.values.toList());
      } catch (_) {
        // The in-memory unified ledger remains usable if persistence is blocked.
      }
    }

    final Map<String, Map<String, dynamic>> unified = {};
    // Index normalized phones to the canonical customer row for Khata merging.
    final Map<String, String> phoneToKey = {};

    String normalizePhone(dynamic value) {
      var digits = (value?.toString() ?? '').replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.length == 12 && digits.startsWith('91')) {
        digits = digits.substring(2);
      } else if (digits.length == 11 && digits.startsWith('0')) {
        digits = digits.substring(1);
      }
      if (digits.length == 10 && RegExp(r'^[6-9][0-9]{9}$').hasMatch(digits)) {
        return digits;
      }
      return '';
    }

    String customerKey({dynamic customerId, dynamic phone, dynamic name}) {
      // Phone is the stable cross-device key when available; backend and local
      // customer IDs may differ after offline sync or cloud restoration.
      final normalizedPhone = normalizePhone(phone);
      if (normalizedPhone.isNotEmpty) return 'phone:$normalizedPhone';

      final id = customerId?.toString().trim() ?? '';
      if (id.isNotEmpty && id != '0' && id.toLowerCase() != 'null') {
        return 'id:$id';
      }

      final normalizedName = (name?.toString() ?? '')
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'\s+'), ' ');
      const genericNames = {
        '',
        'customer',
        'cash customer',
        'walk-in customer',
        'guest customer',
        'unknown',
        'unknown customer',
      };
      if (!genericNames.contains(normalizedName)) return 'name:$normalizedName';
      return '';
    }

    Map<String, dynamic> ensureCustomer({
      dynamic customerId,
      dynamic phone,
      dynamic name,
    }) {
      final key = customerKey(customerId: customerId, phone: phone, name: name);
      if (key.isEmpty) return {};
      final normalizedPhone = normalizePhone(phone);
      if (normalizedPhone.isNotEmpty) {
        phoneToKey.putIfAbsent(normalizedPhone, () => key);
      }

      return unified.putIfAbsent(
        key,
        () => {
          'customer_id': customerId,
          'phone': phone?.toString() ?? '',
          'name': (name?.toString().trim().isNotEmpty ?? false)
              ? name.toString()
              : 'Customer',
          'unified_balance': 0.0,
          'last_transaction': DateTime(1970).toIso8601String(),
          'history': <dynamic>[],
        },
      );
    }

    // Customer directory entries should exist even before they have a pending
    // balance.
    for (final c in customers) {
      if (c is! Map) continue;
      ensureCustomer(
        customerId: c['id'] ?? c['customer_id'],
        phone: c['phone'] ?? c['customer_phone'],
        name: c['name'] ?? c['customer_name'],
      );
    }

    // Build balances strictly from canonical invoice records. Fully-paid
    // invoices stay in history but contribute zero outstanding amount.
    for (final row in canonical.values) {
      final customerPhone = (row['customer_phone'] ?? row['phone'] ?? '')
          .toString()
          .trim();
      final customerId = row['customer_id'] ?? row['customerId'];
      final customerName =
          (row['customer_name'] ?? row['name'] ?? 'Cash Customer').toString();

      final entry = ensureCustomer(
        customerId: customerId,
        phone: customerPhone,
        name: customerName,
      );
      if (entry.isEmpty) continue;

      final total = amount(
        row['total_amount'] ??
            row['total'] ??
            row['amount'] ??
            row['invoice_total'] ??
            row['grand_total'],
      );
      final paid = amount(
        row['paid_amount'] ??
            row['amount_paid'] ??
            row['paid'] ??
            row['received_amount'],
      ).clamp(0.0, total);
      final outstanding = (total - paid).clamp(0.0, double.infinity);

      final normalized = {
        ...row,
        'total_amount': total,
        'paid_amount': paid,
        'pending_amount': outstanding,
        'payment_status': _deriveInvoiceStatus(total, paid),
        'invoice_number':
            row['invoice_number'] ??
            row['sale_id'] ??
            row['invoice_id'] ??
            row['id'],
        'customer_name': customerName,
        'customer_phone': customerPhone,
      };

      (entry['history'] as List<dynamic>).add(normalized);
      final transactionDate =
          row['business_date'] ??
          row['invoice_date'] ??
          row['sale_date'] ??
          row['date'] ??
          row['created_at'];
      if (transactionDate != null) {
        entry['last_transaction'] = transactionDate.toString();
      }
      if (outstanding > 0.01) {
        entry['unified_balance'] =
            (entry['unified_balance'] as double) + outstanding;
      }
    }

    // Legacy manual Khata adjustments are additive for records that have not
    // been attached to a canonical invoice yet. Resolve through phoneToKey
    // first so this always lands on the SAME row the customer's invoices
    // use — otherwise a payment recorded against this phone number (which
    // decrements this balance) can end up on an orphaned duplicate row that
    // never shows in the pending list, making the payment look like it had
    // no effect on the customer's outstanding total.
    for (final pair in khataBalances.entries) {
      final normalizedBalancePhone = normalizePhone(pair.key);
      final key =
          phoneToKey[normalizedBalancePhone] ?? customerKey(phone: pair.key);
      if (key.isEmpty) continue;

      final entry = unified.putIfAbsent(
        key,
        () => {
          'customer_id': null,
          'phone': pair.key,
          'name': 'Customer',
          'unified_balance': 0.0,
          'last_transaction': DateTime.now().toIso8601String(),
          'history': <dynamic>[],
        },
      );
      entry['unified_balance'] =
          (entry['unified_balance'] as double) + pair.value;
    }

    return unified.values.toList();
  }

  static String _deriveInvoiceStatus(double total, double paid) {
    return invoicePaymentStatusFor(total, paid);
  }

  static Future<void> recordUnifiedPayment(
    String customerPhone,
    double amount, {
    String? invoiceId,
    String? invoiceNumber,
    String paymentMethod = 'CASH',
    String? paymentDate,
    String? idempotencyKey,
  }) async {
    return _paymentWriteLock.synchronized(() async {
      if (amount <= 0) {
        throw ArgumentError.value(
          amount,
          'amount',
          'Payment must be greater than zero',
        );
      }

      final invoices = await loadLocalInvoices();

      // Idempotency: replaying the same payment action must never add the
      // payment twice after a timeout/retry.
      if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty) {
        final key = idempotencyKey.trim();
        final alreadyApplied = invoices.any(
          (raw) =>
              raw is Map &&
              PaymentIdempotencyLedger.contains(
                Map<String, dynamic>.from(raw),
                key,
              ),
        );
        if (alreadyApplied) return;
      }

      // Prefer exact invoice settlement. This makes "Mark Paid" an actual
      // payment-state change instead of simply hiding the customer from the UI.
      if (invoiceId != null && invoiceId.trim().isNotEmpty ||
          invoiceNumber != null && invoiceNumber.trim().isNotEmpty) {
        final target = (invoiceId ?? invoiceNumber)!.trim().toLowerCase();
        int index = invoices.indexWhere((raw) {
          if (raw is! Map) return false;
          final row = Map<String, dynamic>.from(raw);
          final ids = [
            row['invoice_id'],
            row['sale_id'],
            row['invoice_number'],
            row['invoiceId'],
            row['backend_id'],
            row['id'],
          ];
          return ids.any((v) => v?.toString().trim().toLowerCase() == target);
        });

        // Also match invoice number separately when invoiceId is numeric.
        if (index < 0 && invoiceNumber != null) {
          final number = invoiceNumber.trim().toLowerCase();
          index = invoices.indexWhere(
            (raw) =>
                raw is Map &&
                raw['invoice_number']?.toString().trim().toLowerCase() ==
                    number,
          );
        }

        if (index >= 0) {
          final row = Map<String, dynamic>.from(invoices[index]);
          final total =
              double.tryParse(
                (row['total_amount'] ??
                        row['total'] ??
                        row['invoice_total'] ??
                        row['grand_total'] ??
                        0)
                    .toString(),
              ) ??
              0.0;
          final currentPaid =
              double.tryParse(
                (row['paid_amount'] ??
                        row['amount_paid'] ??
                        row['paid'] ??
                        row['received_amount'] ??
                        0)
                    .toString(),
              ) ??
              0.0;

          final newPaid = (currentPaid + amount).clamp(0.0, total).toDouble();
          final outstanding = (total - newPaid)
              .clamp(0.0, double.infinity)
              .toDouble();

          row['paid_amount'] = newPaid;
          row['payment_status'] = _deriveInvoiceStatus(total, newPaid);
          row['status'] = row['payment_status'];
          row['pending_amount'] = outstanding;
          row['last_payment_amount'] = amount;
          row['last_payment_method'] = paymentMethod;
          row['payment_method'] = paymentMethod;
          row['paid_at'] =
              paymentDate ?? DateTime.now().toUtc().toIso8601String();
          row['payment_date'] =
              paymentDate ?? DateTime.now().toUtc().toIso8601String();
          if (idempotencyKey != null && idempotencyKey.isNotEmpty) {
            PaymentIdempotencyLedger.remember(row, idempotencyKey);
          }
          row['updated_at'] = DateTime.now().toUtc().toIso8601String();

          invoices[index] = row;
          await saveLocalInvoices(invoices);
          return;
        }
      }

      // Some restored/offline transactions can exist in sales history before
      // an invoice mirror is available. Persist the payment there too.
      if (invoiceId != null || invoiceNumber != null) {
        final sales = await loadSales();
        final targetIds = {
          (invoiceId ?? '').trim().toLowerCase(),
          (invoiceNumber ?? '').trim().toLowerCase(),
        }..removeWhere((v) => v.isEmpty);

        for (var i = 0; i < sales.length; i++) {
          final raw = sales[i];
          if (raw is! Map) continue;
          final sale = Map<String, dynamic>.from(raw);
          final saleIds = {
            (sale['sale_id'] ?? '').toString().trim().toLowerCase(),
            (sale['invoice_number'] ?? '').toString().trim().toLowerCase(),
            (sale['invoice_id'] ?? '').toString().trim().toLowerCase(),
            (sale['id'] ?? '').toString().trim().toLowerCase(),
          }..removeWhere((v) => v.isEmpty);

          if (saleIds.intersection(targetIds).isEmpty) continue;
          if (idempotencyKey != null &&
              idempotencyKey.trim().isNotEmpty &&
              PaymentIdempotencyLedger.contains(sale, idempotencyKey)) {
            return;
          }

          final total =
              double.tryParse(
                (sale['total_amount'] ?? sale['total'] ?? 0).toString(),
              ) ??
              0.0;
          final currentPaid =
              double.tryParse(
                (sale['paid_amount'] ?? sale['amount_paid'] ?? 0).toString(),
              ) ??
              0.0;
          final newPaid = (currentPaid + amount).clamp(0.0, total).toDouble();

          sale['paid_amount'] = newPaid;
          sale['payment_status'] = _deriveInvoiceStatus(total, newPaid);
          sale['status'] = sale['payment_status'];
          sale['pending_amount'] = (total - newPaid)
              .clamp(0.0, double.infinity)
              .toDouble();
          sale['last_payment_amount'] = amount;
          sale['last_payment_method'] = paymentMethod;
          sale['payment_method'] = paymentMethod;
          sale['paid_at'] =
              paymentDate ?? DateTime.now().toUtc().toIso8601String();
          sale['payment_date'] =
              paymentDate ?? DateTime.now().toUtc().toIso8601String();
          if (idempotencyKey != null && idempotencyKey.isNotEmpty) {
            PaymentIdempotencyLedger.remember(sale, idempotencyKey);
          }
          sale['updated_at'] = DateTime.now().toUtc().toIso8601String();
          sales[i] = sale;
          await saveSales(sales);
          return;
        }
      }

      // Legacy/manual customer-level Khata balance. Keep this only for old
      // records that are not attached to a specific invoice yet.
      final balances = await loadKhataBalances();
      final current = balances[customerPhone] ?? 0.0;
      balances[customerPhone] = current - amount;
      await saveKhataBalances(balances);
    });
  }

  static Future<void> updateCustomerBalance(
    String customerId,
    double balance,
  ) async {
    final balances = await loadKhataBalances();
    balances[customerId] = balance;
    await saveKhataBalances(balances);
  }

  // =========== INVENTORY IDEMPOTENCY ===========

  static Future<void> markDeductionProcessed(String saleId) async {
    if (!await _hasValidUserId()) return;
    final box = await _getBox(_idempotencyBoxBase);
    await box.put(saleId, true);
  }

  static Future<bool> isDeductionProcessed(String saleId) async {
    if (!await _hasValidUserId()) return false;
    final box = await _getBox(_idempotencyBoxBase);
    return box.get(saleId) == true;
  }

  // =========== EXPENSES ===========

  static Future<void> saveExpenses(List<dynamic> expenses) async {
    if (!await _hasValidUserId()) return;
    final box = await _getBox(_expensesBoxBase);
    await box.put('all_expenses', expenses);
    if (kDebugMode)
      debugPrint('💾 [LocalStorage] Saved ${expenses.length} expenses');
  }

  static Future<List<dynamic>> loadExpenses() async {
    if (!await _hasValidUserId()) return [];
    final box = await _getBox(_expensesBoxBase);
    final data = box.get('all_expenses', defaultValue: []);
    return List<dynamic>.from(data);
  }

  // =========== INVENTORY ===========

  static Future<void> saveInventory(List<dynamic> inventory) async {
    if (!await _hasValidUserId()) return;
    final box = await _getBox(_inventoryBoxBase);
    await box.put('all_inventory', inventory);
    if (kDebugMode)
      debugPrint('💾 [LocalStorage] Saved ${inventory.length} inventory items');
  }

  static Future<List<dynamic>> loadInventory() async {
    if (!await _hasValidUserId()) return [];
    final box = await _getBox(_inventoryBoxBase);
    final data = box.get('all_inventory', defaultValue: []);
    return List<dynamic>.from(data);
  }

  // =========== SYSTEM ISOLATION & LOGOUT ===========

  /// Clears only session-specific cache.
  /// BUSINESS DATA (Sales/Inventory) in Hive remains untouched but inaccessible
  /// until the user logs back in (since it's keyed by userId).
  static Future<void> clearSessionData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('session_cache');
    if (kDebugMode)
      debugPrint(
        '🧹 [LocalStorage] Session data cleared (Business records preserved)',
      );
  }

  // =========== LEGACY SUPPORT & SHPREFS WRAPPERS ===========

  Future<String?> getString(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  Future<void> setString(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  // =========== BACKUP & RECOVERY PROTOCOL ===========
  static Future<String?> exportSecureBackup() async {
    try {
      final sales = await loadSales();
      final products = await loadLocalProducts();
      final backendProducts = await loadBackendProducts();
      final customers = await loadLocalCustomers();
      final invoices = await loadLocalInvoices();
      final inventory = await loadInventory();
      final purchaseOrders = await loadPurchaseOrders();
      final expenses = await loadExpenses();
      final khataBalances = await loadKhataBalances();
      final prefs = await SharedPreferences.getInstance();

      final Map<String, dynamic> backupData = {
        'timestamp': DateTime.now().toIso8601String(),
        'schema_version': _schemaVersion,
        'user_id': await _getUserId(),
        'sales': sales,
        'products': products,
        'backend_products': backendProducts,
        'customers': customers,
        'invoices': invoices,
        'inventory': inventory,
        'purchase_orders': purchaseOrders,
        'expenses': expenses,
        'khata_balances': khataBalances,
        'scoped_preferences': prefs
            .getKeys()
            .where((k) => !k.contains('token') && !k.contains('password'))
            .fold<Map<String, dynamic>>({}, (m, k) {
              final v = prefs.get(k);
              if (v is String || v is num || v is bool || v is List<String>)
                m[k] = v;
              return m;
            }),
      };

      final jsonString = jsonEncode(backupData);
      final dir = await getApplicationDocumentsDirectory();
      final file = File(
        '${dir.path}/retail_mind_backup_${DateTime.now().millisecondsSinceEpoch}.json',
      );
      await file.writeAsString(jsonString);

      if (kDebugMode) debugPrint('✅ Backup exported to ${file.path}');
      return file.path;
    } catch (e) {
      if (kDebugMode) debugPrint('❌ Backup failed: $e');
      return null;
    }
  }

  static Future<bool> importSecureBackup(String jsonPayload) async {
    try {
      final decoded = jsonDecode(jsonPayload);
      if (decoded is! Map) {
        throw const FormatException('Backup root must be a JSON object.');
      }
      final backupData = Map<String, dynamic>.from(decoded);

      final expectedUser = await _getUserId();
      if (expectedUser == null || expectedUser <= 0) {
        throw StateError('Log in before restoring a user-scoped backup.');
      }
      final backupUser = int.tryParse(backupData['user_id']?.toString() ?? '');
      if (backupUser == null || backupUser <= 0) {
        throw const FormatException(
          'Backup does not contain a verifiable account ID.',
        );
      }
      if (backupUser != expectedUser) {
        throw StateError('Backup belongs to a different account.');
      }

      // Validate each included collection before the first write. A missing
      // key indicates an older backup schema, not an empty dataset.
      List<dynamic> readRecordList(String key) {
        if (!backupData.containsKey(key)) return <dynamic>[];
        final raw = backupData[key];
        if (raw is! List) {
          throw FormatException('Backup field $key must be a list.');
        }
        final records = <dynamic>[];
        for (var index = 0; index < raw.length; index++) {
          final row = raw[index];
          if (row is! Map) {
            throw FormatException(
              'Backup field $key has an invalid record at index $index.',
            );
          }
          records.add(Map<String, dynamic>.from(row));
        }
        return records;
      }

      Map<String, dynamic> readLocalProducts() {
        if (!backupData.containsKey('products')) {
          return <String, dynamic>{};
        }
        final raw = backupData['products'];
        if (raw is Map) return Map<String, dynamic>.from(raw);
        // Earlier backup formats stored local products as a list.
        if (raw is List) {
          final result = <String, dynamic>{};
          for (var index = 0; index < raw.length; index++) {
            final row = raw[index];
            if (row is! Map) {
              throw FormatException(
                'Backup products has an invalid record at index $index.',
              );
            }
            final product = Map<String, dynamic>.from(row);
            final key =
                (product['product_id'] ??
                        product['id'] ??
                        product['barcode'] ??
                        product['sku'] ??
                        '')
                    .toString()
                    .trim();
            if (key.isEmpty) {
              throw FormatException(
                'Backup product at index $index has no stable key.',
              );
            }
            result[key] = product;
          }
          return result;
        }
        throw const FormatException(
          'Backup field products must be an object or a list.',
        );
      }

      Map<String, double> readKhataBalances() {
        if (!backupData.containsKey('khata_balances')) {
          return <String, double>{};
        }
        final raw = backupData['khata_balances'];
        if (raw is! Map) {
          throw const FormatException(
            'Backup field khata_balances must be an object.',
          );
        }
        final result = <String, double>{};
        for (final entry in raw.entries) {
          final value = entry.value;
          final parsed = value is num
              ? value.toDouble()
              : double.tryParse(value?.toString() ?? '');
          if (parsed == null || !parsed.isFinite) {
            throw FormatException(
              'Backup contains an invalid Khata balance for ' +
                  entry.key.toString(),
            );
          }
          result[entry.key.toString()] = parsed;
        }
        return result;
      }

      final sales = readRecordList('sales');
      final backendProducts = readRecordList('backend_products');
      final customers = readRecordList('customers');
      final invoices = readRecordList('invoices');
      final inventory = readRecordList('inventory');
      final purchaseOrders = readRecordList('purchase_orders');
      final expenses = readRecordList('expenses');
      final products = readLocalProducts();
      final backupBalances = readKhataBalances();

      // Restore additively and idempotently. Never clear a live box as part of
      // a multi-box restore; an interrupted restore must not erase business data.
      if (backupData.containsKey('sales')) {
        final existing = await loadSales();
        await saveSales(<dynamic>[...existing, ...sales]);
      }

      if (backupData.containsKey('products')) {
        final existing = await loadLocalProducts();
        await saveLocalProducts(<String, dynamic>{...products, ...existing});
      }

      if (backupData.containsKey('backend_products')) {
        final existing = await loadBackendProducts();
        final merged = CacheConsistencyService.mergeLists(
          existing,
          backendProducts,
          dataset: 'inventory',
        );
        await saveBackendProducts(merged);
      }

      if (backupData.containsKey('customers')) {
        final existing = await loadLocalCustomers();
        final merged = CacheConsistencyService.mergeLists(
          existing,
          customers,
          dataset: 'customers',
        );
        await saveLocalCustomers(merged);
      }

      if (backupData.containsKey('invoices')) {
        // Normal invoice reads use manual_invoices. Migrate any legacy rows
        // from all_invoices and write through the canonical storage method.
        final invoiceBox = await _getBox(_invoicesBoxBase);
        final legacy = invoiceBox.get('all_invoices', defaultValue: const []);
        final legacyRows = legacy is List
            ? legacy
                  .whereType<Map>()
                  .map((row) => Map<String, dynamic>.from(row))
                  .toList()
            : <Map<String, dynamic>>[];
        await saveLocalInvoices(<dynamic>[...legacyRows, ...invoices]);
      }

      if (backupData.containsKey('inventory')) {
        final existing = await loadInventory();
        final merged = CacheConsistencyService.mergeLists(
          existing,
          inventory,
          dataset: 'inventory',
        );
        await saveInventory(merged);
      }

      if (backupData.containsKey('purchase_orders')) {
        final existing = await loadPurchaseOrders();
        final merged = CacheConsistencyService.mergeLists(
          existing,
          purchaseOrders,
          dataset: 'purchase_orders',
        );
        await savePurchaseOrders(merged);
      }

      if (backupData.containsKey('expenses')) {
        final existing = await loadExpenses();
        final merged = CacheConsistencyService.mergeLists(
          existing,
          expenses,
          dataset: 'expenses',
        );
        await saveExpenses(merged);
      }

      if (backupData.containsKey('khata_balances')) {
        final existing = await loadKhataBalances();
        // Existing device values take precedence; backup fills missing keys.
        await saveKhataBalances(<String, double>{
          ...backupBalances,
          ...existing,
        });
      }

      if (kDebugMode) {
        debugPrint(
          '✅ Additive backup import completed for account ' +
              expectedUser.toString(),
        );
      }
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('❌ Backup import failed: $e');
      return false;
    }
  }

  // =========== CONFLICT RESOLUTION ===========
  static List<dynamic> syncLedgerWithConflictResolution(
    List<dynamic> localLedger,
    List<dynamic> cloudLedger,
  ) {
    return CacheConsistencyService.mergeLists(
      localLedger,
      cloudLedger,
      dataset: 'invoices',
    );
  }

  // =========== REFUND WORKFLOW ===========
  static Future<bool> executeRefund(String invoiceId) async {
    try {
      final salesBox = await _getBox(_salesBoxBase, encrypted: true);
      final productsBox = await _getBox(_productsBoxBase, encrypted: true);

      final currentSales = List<dynamic>.from(
        salesBox.get('all_sales', defaultValue: []),
      );
      final currentProducts = List<dynamic>.from(
        productsBox.get('all_products', defaultValue: []),
      );

      final saleIndex = currentSales.indexWhere(
        (s) => s['invoice_id'] == invoiceId || s['id'] == invoiceId,
      );
      if (saleIndex == -1) throw Exception('Invoice not found');

      final sale = Map<String, dynamic>.from(currentSales[saleIndex]);
      if (sale['status'] == 'REFUNDED') throw Exception('Already refunded');

      // Restore Inventory
      final items = List<dynamic>.from(sale['items'] ?? []);
      for (var item in items) {
        final productId =
            item['id']?.toString() ?? item['product_id']?.toString() ?? '';
        final double qtyToRestore =
            double.tryParse(item['qty']?.toString() ?? '1') ?? 1.0;

        final pIndex = currentProducts.indexWhere(
          (p) => p['id']?.toString() == productId,
        );
        if (pIndex != -1) {
          final p = Map<String, dynamic>.from(currentProducts[pIndex]);
          final currentStock =
              double.tryParse(p['stock']?.toString() ?? '0') ?? 0.0;

          p['stock'] = (currentStock + qtyToRestore).toString();
          p['last_updated'] = DateTime.now().millisecondsSinceEpoch;
          currentProducts[pIndex] = p;
        }
      }

      // Update Sale Status
      sale['status'] = 'REFUNDED';
      sale['last_updated'] = DateTime.now().millisecondsSinceEpoch;
      currentSales[saleIndex] = sale;

      // Batch Commit
      await productsBox.put('all_products', currentProducts);
      await salesBox.put('all_sales', currentSales);

      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('❌ Refund Failed: ');
      return false;
    }
  }
}
