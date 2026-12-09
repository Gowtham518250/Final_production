import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../live_translated_text.dart';
import '../../online_order_service.dart';
import '../../online_store_service.dart';
import '../../visual_widgets.dart' show AppColors;

const Color _ink = Color(0xFF0F172A);
const Color _inkSoft = Color(0xFF475569);
const Color _line = Color(0xFFCBD5E1);
const Color _page = Color(0xFFF1F5F9);

TextStyle _t(
  double size, {
  FontWeight weight = FontWeight.w500,
  Color color = _ink,
}) => GoogleFonts.poppins(fontSize: size, fontWeight: weight, color: color);

String formatHubRupees(num value) =>
    '\u20B9${NumberFormat.decimalPattern('en_IN').format(value.round())}';

enum OnlineStoreStatus { checking, live, offline, unknown }

class OnlineHubStats {
  const OnlineHubStats({
    required this.pending,
    required this.todayOrders,
    required this.todayPaid,
    required this.todayRevenue,
    required this.totalOrders,
    required this.totalPaid,
    required this.totalRevenue,
  });
  final int pending, todayOrders, todayPaid, totalOrders, totalPaid;
  final double todayRevenue, totalRevenue;
  factory OnlineHubStats.fromAnalytics(Map<String, dynamic> m) {
    int i(String k) => (m[k] as num?)?.toInt() ?? 0;
    double d(String k) => (m[k] as num?)?.toDouble() ?? 0.0;
    return OnlineHubStats(
      pending: i('pending'),
      todayOrders: i('todayCount'),
      todayPaid: i('todayPaidCount'),
      todayRevenue: d('todayRevenue'),
      totalOrders: i('totalCount'),
      totalPaid: i('totalPaidCount'),
      totalRevenue: d('totalRevenue'),
    );
  }
}

class OnlineStoreHubPage extends StatefulWidget {
  const OnlineStoreHubPage({super.key});
  @override
  State<OnlineStoreHubPage> createState() => _OnlineStoreHubPageState();
}

class _OnlineStoreHubPageState extends State<OnlineStoreHubPage> {
  bool _loading = true;
  bool _loadFailed = false;
  bool? _storeLive;
  OnlineHubStats? _stats;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    var failed = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final shopId = (prefs.getInt('user_id') ?? prefs.getInt('userId') ?? 0)
          .toString();
      final values = await Future.wait<Map<String, dynamic>>([
        OnlineStoreService.getOnlineSettings(),
        OnlineOrderService.getAnalytics(shopId),
      ]);
      final settings = values[0];
      final analytics = values[1];
      final settingsOk = settings['success'] == true;
      final analyticsOk = analytics['available'] == true;
      failed = !settingsOk || !analyticsOk;
      if (!mounted) return;
      setState(() {
        if (settingsOk)
          _storeLive = settings['is_online_store_enabled'] == true;
        if (analyticsOk) _stats = OnlineHubStats.fromAnalytics(analytics);
      });
    } catch (e) {
      failed = true;
      debugPrint('Online store hub refresh failed: $e');
    } finally {
      if (mounted)
        setState(() {
          _loading = false;
          _loadFailed = failed;
        });
    }
  }

  Future<void> _open(String route) async {
    await Navigator.pushNamed(context, route);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final status = _storeLive == null
        ? (_loading ? OnlineStoreStatus.checking : OnlineStoreStatus.unknown)
        : (_storeLive! ? OnlineStoreStatus.live : OnlineStoreStatus.offline);
    return OnlineStoreHubView(
      status: status,
      stats: _stats,
      loading: _loading,
      loadFailed: _loadFailed,
      onRefresh: _load,
      onOpenOrders: () => _open('/online-orders'),
      onOpenInventory: () => _open('/inventory'),
      onOpenSetup: () => _open('/online-store-manager'),
    );
  }
}

class OnlineStoreHubView extends StatelessWidget {
  const OnlineStoreHubView({
    super.key,
    required this.status,
    required this.stats,
    required this.loading,
    required this.loadFailed,
    required this.onRefresh,
    required this.onOpenOrders,
    required this.onOpenInventory,
    required this.onOpenSetup,
  });
  final OnlineStoreStatus status;
  final OnlineHubStats? stats;
  final bool loading, loadFailed;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenOrders, onOpenInventory, onOpenSetup;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? const Color(0xFF0A101D) : const Color(0xFFF4F7FC);
    final cardBg = isDark ? const Color(0xFF131D31) : Colors.white;
    final borderCol = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE2E8F0);
    final ink = isDark ? Colors.white : const Color(0xFF0F2447);
    final inkSoft = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
    const brandIndigo = Color(0xFF4F46E5);
    const brandTeal = Color(0xFF0D9488);

    final s = stats;
    final live = status == OnlineStoreStatus.live;
    final statusLabel = status == OnlineStoreStatus.checking
        ? 'CHECKING'
        : status == OnlineStoreStatus.unknown
        ? 'STATUS UNKNOWN'
        : live
        ? 'LIVE'
        : 'OFFLINE';
    final headline = status == OnlineStoreStatus.checking
        ? 'Checking your online store…'
        : status == OnlineStoreStatus.unknown
        ? 'Online store status unavailable'
        : live
        ? 'Your online store is LIVE'
        : 'Your online store is OFFLINE';

    Widget metric(
      String label,
      String value,
      IconData icon,
      Color accent,
    ) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.30 : 0.18),
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : accent).withValues(
              alpha: isDark ? 0.22 : 0.06,
            ),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: _t(22, weight: FontWeight.w800, color: ink),
          ),
          const SizedBox(height: 3),
          LiveTranslatedText(
            label,
            style: _t(12, weight: FontWeight.w500, color: inkSoft),
          ),
        ],
      ),
    );

    Widget action(
      IconData icon,
      String title,
      String subtitle,
      Color accent,
      VoidCallback tap,
    ) => Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            border: Border.all(color: borderCol),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LiveTranslatedText(
                      title,
                      style: _t(14.5, weight: FontWeight.w700, color: ink),
                    ),
                    const SizedBox(height: 2),
                    LiveTranslatedText(
                      subtitle,
                      style: _t(12, color: inkSoft),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: inkSoft),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: cardBg,
        foregroundColor: ink,
        surfaceTintColor: cardBg,
        elevation: 0,
        title: LiveTranslatedText(
          'Online Store',
          style: _t(19, weight: FontWeight.w800, color: ink),
        ),
        actions: [
          IconButton(
            onPressed: loading ? null : () => onRefresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: live
                          ? const [
                              Color(0xFF0F2447),
                              Color(0xFF1B3A6B),
                              Color(0xFF312E81),
                            ]
                          : const [Color(0xFF1E293B), Color(0xFF334155)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0F2447).withValues(alpha: 0.22),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.storefront_rounded,
                              color: live
                                  ? const Color(0xFF2DD4BF)
                                  : Colors.white70,
                              size: 24,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: live
                                  ? const Color(0xFF10B981).withValues(alpha: 0.22)
                                  : Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: live
                                    ? const Color(0xFF34D399)
                                    : Colors.white24,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (live)
                                  Container(
                                    width: 7,
                                    height: 7,
                                    margin: const EdgeInsets.only(right: 6),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF34D399),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                Text(
                                  statusLabel,
                                  style: _t(
                                    11,
                                    weight: FontWeight.w800,
                                    color: live
                                        ? const Color(0xFFA7F3D0)
                                        : Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      LiveTranslatedText(
                        headline,
                        style: _t(22, weight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      LiveTranslatedText(
                        live
                            ? 'Customers can discover your shop and place online orders.'
                            : 'Manage your online store settings and make it available to customers.',
                        style: _t(
                          13.5,
                          color: Colors.white.withValues(alpha: 0.82),
                        ),
                      ),
                      if (loadFailed) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Some information could not be refreshed. Pull down to try again.',
                          style: _t(12, color: const Color(0xFFFCD34D)),
                        ),
                      ],
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: onOpenSetup,
                          icon: const Icon(Icons.tune_rounded),
                          label: LiveTranslatedText(
                            live
                                ? 'Manage online store'
                                : 'Set up online store',
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: live
                                ? const Color(0xFF2DD4BF)
                                : Colors.white,
                            foregroundColor: const Color(0xFF0F2447),
                            textStyle: _t(14.5, weight: FontWeight.w800),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                LiveTranslatedText(
                  'Orders at a glance',
                  style: _t(17, weight: FontWeight.w800, color: ink),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: metric(
                        'Waiting orders',
                        s?.pending.toString() ?? (loading ? '…' : '—'),
                        Icons.pending_actions_rounded,
                        const Color(0xFFD97706),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: metric(
                        'Today orders',
                        s?.todayOrders.toString() ?? (loading ? '…' : '—'),
                        Icons.shopping_bag_rounded,
                        brandIndigo,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: metric(
                        'Today revenue',
                        s == null
                            ? (loading ? '…' : '—')
                            : formatHubRupees(s.todayRevenue),
                        Icons.currency_rupee_rounded,
                        brandTeal,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: metric(
                        'Total revenue',
                        s == null
                            ? (loading ? '…' : '—')
                            : formatHubRupees(s.totalRevenue),
                        Icons.trending_up_rounded,
                        const Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                LiveTranslatedText(
                  'Quick actions',
                  style: _t(17, weight: FontWeight.w800, color: ink),
                ),
                const SizedBox(height: 10),
                action(
                  Icons.receipt_long_rounded,
                  'View new orders',
                  'Review, accept, or reject customer orders',
                  brandIndigo,
                  onOpenOrders,
                ),
                const SizedBox(height: 10),
                action(
                  Icons.inventory_2_rounded,
                  'Manage inventory',
                  'Check products listed in your online store',
                  brandTeal,
                  onOpenInventory,
                ),
                const SizedBox(height: 10),
                action(
                  Icons.settings_rounded,
                  'Store settings',
                  'Update availability and shop details',
                  const Color(0xFF64748B),
                  onOpenSetup,
                ),
                const SizedBox(height: 18),
                if (s != null)
                  Center(
                    child: Text(
                      '${s.totalOrders} total orders • ${s.totalPaid} paid • ${s.todayPaid} paid today',
                      style: _t(12, color: inkSoft),
                    ),
                  ),
                if (status == OnlineStoreStatus.unknown)
                  Center(
                    child: Text(
                      'Statistics are hidden until the server confirms the latest values.',
                      style: _t(12, color: inkSoft),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
