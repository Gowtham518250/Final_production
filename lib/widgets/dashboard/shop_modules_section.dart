import '../../live_translated_text.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../security_service.dart';
import '../../app_localizations.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../local_storage_service.dart';
import '../../premium_ui.dart';
import '../../visual_widgets.dart';
import '../../screens/owner/online_store_hub_page.dart';
import '../../first_release_features.dart';

class ShopModulesSection extends StatefulWidget {
  final VoidCallback onModuleClosed;

  const ShopModulesSection({Key? key, required this.onModuleClosed})
    : super(key: key);

  @override
  State<ShopModulesSection> createState() => _ShopModulesSectionState();
}

class _ShopModulesSectionState extends State<ShopModulesSection> {
  int _inventoryCount = 0;
  int _invoicesCount = 0;
  int _attendanceCount = 0;

  @override
  void initState() {
    super.initState();
    _loadOriginalData();
  }

  Future<void> _loadOriginalData() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Inventory Count
      try {
        final prods = await LocalStorageService.loadBackendProducts();
        _inventoryCount = prods.length;
      } catch (e) {
        debugPrint('[ShopModules] Failed to load inventory: $e');
      }

      // 2. Invoices Count
      try {
        final email = prefs.getString('email') ?? 'default';
        final rawSales =
            prefs.getString('all_sales_$email') ??
            prefs.getString('all_sales') ??
            '[]';
        final List<dynamic> sales = json.decode(rawSales);
        _invoicesCount = sales.where((s) {
          final status =
              s['payment_status']?.toString().toUpperCase() ?? 'PAID';
          return status == 'UNPAID' || status == 'PARTIAL';
        }).length;
      } catch (e) {
        debugPrint('[ShopModules] Failed to load invoices: $e');
      }

      // 3. Attendance Count
      try {
        // Attempt to find any worker key for this shopkeeper or fallback to scanning keys
        final keys = prefs.getKeys();
        final workerKey = keys.firstWhere(
          (k) => k.startsWith('workers_'),
          orElse: () => 'workers_default',
        );
        final workersJson = prefs.getString(workerKey) ?? '[]';
        final List<dynamic> workers = json.decode(workersJson);
        _attendanceCount = workers.length;
      } catch (e) {
        debugPrint('[ShopModules] Failed to load workers: $e');
      }

      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('[ShopModules] Error loading shop metrics: $e');
    }
  }

  void _showShopModulesSheet(BuildContext context) {
    final navContext = context;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: LiveTranslatedText(
                  'Shop modules',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1F2937),
                  ),
                ),
              ),
              Wrap(
                spacing: 12,
                runSpacing: 16,
                children: [
                  _buildSheetItem(
                    ctx,
                    color: AppColors.brandEmerald,
                    icon: Icons.inventory_2_rounded,
                    label: 'Stock',
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(
                        navContext,
                        '/inventory',
                      ).then((_) => widget.onModuleClosed());
                    },
                  ),
                  _buildSheetItem(
                    ctx,
                    color: AppColors.brandEmerald,
                    icon: Icons.fact_check_rounded,
                    label: 'Attendance',
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(
                        navContext,
                        '/attendance',
                      ).then((_) => widget.onModuleClosed());
                    },
                  ),
                  _buildSheetItem(
                    ctx,
                    color: AppColors.upiBlue,
                    icon: Icons.groups_rounded,
                    label: 'Customers',
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(
                        navContext,
                        '/customers',
                      ).then((_) => widget.onModuleClosed());
                    },
                  ),
                  _buildSheetItem(
                    ctx,
                    color: AppColors.kiranaAmber,
                    icon: Icons.menu_book_rounded,
                    label: 'Khata',
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(
                        navContext,
                        '/invoices',
                      ).then((_) => widget.onModuleClosed());
                    },
                  ),
                  _buildSheetItem(
                    ctx,
                    color: AppColors.primaryNavy,
                    icon: Icons.badge_rounded,
                    label: 'Workers',
                    onTap: () async {
                      Navigator.pop(ctx);
                      if (await SecurityService.verifyMasterPin(navContext)) {
                        if (!navContext.mounted) return;
                        Navigator.pushNamed(
                          navContext,
                          '/worker-management',
                        ).then((_) => widget.onModuleClosed());
                      }
                    },
                  ),
                  _buildSheetItem(
                    ctx,
                    color: AppColors.kiranaAmber,
                    icon: Icons.menu_book_rounded,
                    label: 'Khata\nLedger',
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(
                        navContext,
                        '/khata',
                      ).then((_) => widget.onModuleClosed());
                    },
                  ),
                  _buildSheetItem(
                    ctx,
                    color: AppColors.danger,
                    icon: Icons.account_balance_wallet_rounded,
                    label: 'Expense\nTracker',
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(
                        navContext,
                        '/expense',
                      ).then((_) => widget.onModuleClosed());
                    },
                  ),
                  _buildSheetItem(
                    ctx,
                    color: AppColors.upiBlue,
                    icon: Icons.account_balance_rounded,
                    label: 'Bank\nRecon',
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(navContext, '/bank-statement-parser');
                    },
                  ),
                  if (FirstReleaseFeatureFlags.growMyShop)
                    _buildSheetItem(
                      ctx,
                      color: const Color(0xFF7C3AED),
                      icon: Icons.auto_awesome_rounded,
                      label: 'Retail\nGrowth',
                      subtitle: 'AI & analytics',
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.pushNamed(
                          navContext,
                          '/retail-growth',
                        ).then((_) => widget.onModuleClosed());
                      },
                    ),
                  if (FirstReleaseFeatureFlags.onlineShopping)
                    _buildSheetItem(
                      ctx,
                      color: AppColors.upiBlue,
                      icon: Icons.storefront_rounded,
                      label: 'Online\nStore',
                      subtitle: 'Marketplace & orders',
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          navContext,
                          MaterialPageRoute(
                            builder: (_) => const OnlineStoreHubPage(),
                          ),
                        ).then((_) => widget.onModuleClosed());
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSheetItem(
    BuildContext context, {
    required Color color,
    required IconData icon,
    required String label,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return BouncingWidget(
      onTap: onTap,
      child: SizedBox(
        width: (MediaQuery.of(context).size.width - 48 - 24) / 3, // 3 columns
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 8),
            LiveTranslatedText(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF4B5563),
                height: 1.2,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              LiveTranslatedText(
                subtitle,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4, left: 16, right: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4F46E5).withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryNavy.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.layers_rounded,
                      color: AppColors.primaryNavy,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  LiveTranslatedText(
                    'Shop Modules',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryNavy,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => _showShopModulesSheet(context),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.upiBlue,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Row(
                  children: [
                    LiveTranslatedText(
                      'View All',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 12),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildOwnerQuickTile(
                  color: AppColors.brandEmerald,
                  icon: Icons.inventory_2_outlined,
                  label: 'Stock',
                  subtitle:
                      '$_inventoryCount ${AppLocalizations.of(context).translate('Items')}',
                  onTap: () => Navigator.pushNamed(
                    context,
                    '/inventory',
                  ).then((_) => widget.onModuleClosed()),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildOwnerQuickTile(
                  color: AppColors.kiranaAmber,
                  icon: Icons.menu_book_rounded,
                  label: 'Khata',
                  subtitle:
                      '$_invoicesCount ${AppLocalizations.of(context).translate('Pending')}',
                  onTap: () => Navigator.pushNamed(
                    context,
                    '/invoices',
                  ).then((_) => widget.onModuleClosed()),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildOwnerQuickTile(
                  color: AppColors.brandEmerald,
                  icon: Icons.fact_check_rounded,
                  label: 'Attendance',
                  subtitle:
                      '$_attendanceCount ${AppLocalizations.of(context).translate('Staff')}',
                  onTap: () => Navigator.pushNamed(
                    context,
                    '/attendance',
                  ).then((_) => widget.onModuleClosed()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOwnerQuickTile({
    required Color color,
    required IconData icon,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return BouncingWidget(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(height: 6),
            LiveTranslatedText(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1F2937),
                height: 1.1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 9,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF6B7280),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
