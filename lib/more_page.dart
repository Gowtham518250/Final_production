import 'live_translated_text.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'tutorial_service.dart';
import 'tour/tour_manager.dart';
import 'visual_widgets.dart';
import 'first_release_features.dart';
import 'owner_mode_access_gate.dart';

/// A mobile-first hub for less frequently used Retail Mind modules.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  static const Color _ink = Color(0xFF172554);
  static const Color _muted = Color(0xFF64748B);
  static const Color _primary = Color(0xFF4F46E5);

  static List<_MoreAction> _actionsForRole(bool isStaffMode) => [
    if (FirstReleaseFeatureFlags.onlineShopping)
      const _MoreAction(
        title: 'Online orders',
        subtitle: 'Customer website orders',
        icon: Icons.shopping_bag_rounded,
        color: Color(0xFFD97706),
        route: '/online-orders',
      ),
    const _MoreAction(
      title: 'Gift cards',
      subtitle: 'Issue and redeem cards',
      icon: Icons.card_giftcard_rounded,
      color: Color(0xFFDB2777),
      route: '/gift-cards',
    ),
    if (!isStaffMode)
      const _MoreAction(
        title: 'AI Ask',
        subtitle: 'Ask about your shop data',
        icon: Icons.auto_awesome_rounded,
        color: Color(0xFF7C3AED),
        route: '/query',
      ),
    if (!isStaffMode)
      const _MoreAction(
        title: 'Shop profile',
        subtitle: 'Business details',
        icon: Icons.storefront_rounded,
        color: Color(0xFF4F46E5),
        route: '/shop-profile',
      ),
    const _MoreAction(
      title: 'Purchase orders',
      subtitle: 'Supplier orders and receiving',
      icon: Icons.shopping_cart_checkout_rounded,
      color: Color(0xFFF59E0B),
      route: '/purchase-orders',
    ),
    if (FirstReleaseFeatureFlags.onlineShopping)
      const _MoreAction(
        title: 'Online store',
        subtitle: 'Manage your storefront',
        icon: Icons.storefront_rounded,
        color: Color(0xFF0D9488),
        route: '/online-store',
      ),
    if (FirstReleaseFeatureFlags.onlineShopping)
      const _MoreAction(
        title: 'Store settings',
        subtitle: 'Shopping preferences',
        icon: Icons.tune_rounded,
        color: Color(0xFF7C3AED),
        route: '/online-shopping-config',
      ),
    if (!isStaffMode)
      const _MoreAction(
        title: 'Staff & workers',
        subtitle: 'Team management',
        icon: Icons.badge_rounded,
        color: Color(0xFF2563EB),
        route: '/worker-management',
      ),
    const _MoreAction(
      title: 'Attendance',
      subtitle: 'Sessions and hours',
      icon: Icons.fact_check_rounded,
      color: Color(0xFF059669),
      route: '/attendance',
    ),
    const _MoreAction(
      title: 'Inventory',
      subtitle: 'Products and stock',
      icon: Icons.inventory_2_rounded,
      color: Color(0xFF0891B2),
      route: '/inventory',
    ),
    if (!isStaffMode)
      const _MoreAction(
        title: 'Reports & analytics',
        subtitle: 'Business performance',
        icon: Icons.analytics_rounded,
        color: Color(0xFFDB2777),
        route: '/analytics',
      ),
    const _MoreAction(
      title: 'Transactions',
      subtitle: 'Recent activity',
      icon: Icons.history_rounded,
      color: Color(0xFF475569),
      route: '/recent-transactions',
    ),
    if (!isStaffMode)
      const _MoreAction(
        title: 'Help & support',
        subtitle: 'Chat with the AI assistant',
        icon: Icons.support_agent_rounded,
        color: Color(0xFFEA5808),
        route: '/chatbot-help',
      ),
    const _MoreAction(
      title: 'Replay first-sale guide',
      subtitle: 'Pointing hand on New Bill again',
      icon: Icons.touch_app_rounded,
      color: Color(0xFF4F46E5),
      replayFirstSaleCoach: true,
    ),
    const _MoreAction(
      title: 'Replay feature tours',
      subtitle: 'See how to use each feature again',
      icon: Icons.help_outline_rounded,
      color: Color(0xFF0891B2),
      replayTours: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: OwnerModeAccessGate.isWorkerMode(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(title: const Text('More')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        // If role state cannot be loaded, fail closed for owner-only actions.
        final isStaffMode = snapshot.hasError || snapshot.data == true;
        final actions = _actionsForRole(isStaffMode);
        return _buildContent(context, actions);
      },
    );
  }

  Widget _buildContent(BuildContext context, List<_MoreAction> actions) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
        title: LiveTranslatedText(
          'More',
          style: GoogleFonts.poppins(
            color: _ink,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        surfaceTintColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 760 ? 3 : 2;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF4338CA),
                        Color(0xFF6366F1),
                        Color(0xFF3B82F6),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    boxShadow: [
                      BoxShadow(
                        color: _primary.withValues(alpha: 0.18),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(17),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.24),
                          ),
                        ),
                        child: const Icon(
                          Icons.store_rounded,
                          color: Colors.white,
                          size: 29,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LiveTranslatedText(
                              'Your shop workspace',
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            LiveTranslatedText(
                              'Settings, team tools, reports and more in one place.',
                              style: GoogleFonts.poppins(
                                color: Colors.white.withValues(alpha: 0.86),
                                fontSize: 11,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 22,
                      decoration: BoxDecoration(
                        color: _primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    LiveTranslatedText(
                      'Manage your shop',
                      style: GoogleFonts.poppins(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: actions.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 11,
                    mainAxisSpacing: 11,
                    childAspectRatio: constraints.maxWidth >= 760 ? 1.7 : 1.35,
                  ),
                  itemBuilder: (context, index) {
                    final action = actions[index];
                    return _MoreActionCard(
                      action: action,
                      onTap: () => _onActionTap(context, action),
                    );
                  },
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadii.button),
                    border: Border.all(color: const Color(0xFFE5EAF3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.cloud_sync_rounded,
                        color: _primary,
                        size: 22,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LiveTranslatedText(
                              'Offline-first workspace',
                              style: GoogleFonts.poppins(
                                color: _ink,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            LiveTranslatedText(
                              'Keep working during connection drops. Pending changes sync through the app’s existing queue.',
                              style: GoogleFonts.poppins(
                                color: _muted,
                                fontSize: 10.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MoreAction {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String? route;
  final bool replayFirstSaleCoach;
  final bool replayTours;

  const _MoreAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.route,
    this.replayFirstSaleCoach = false,
    this.replayTours = false,
  });
}

Future<void> _onActionTap(BuildContext context, _MoreAction action) async {
  if (action.replayFirstSaleCoach) {
    await TutorialService.resetFirstSaleCoach();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/dashboard', (route) => false);
    return;
  }
  if (action.replayTours) {
    await TourManager.instance.resetAllTours();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Feature tours reset. They will show again on next visit.',
        ),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 2),
      ),
    );
    Navigator.pushNamedAndRemoveUntil(context, '/dashboard', (route) => false);
    return;
  }
  final route = action.route;
  if (route == null || route.isEmpty) return;
  Navigator.pushNamed(context, route);
}

class _MoreActionCard extends StatelessWidget {
  final _MoreAction action;
  final VoidCallback onTap;

  const _MoreActionCard({super.key, required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5EAF3)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF172554).withValues(alpha: 0.025),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: action.color.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(AppRadii.input),
                    ),
                    child: Icon(action.icon, color: action.color, size: 21),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.arrow_outward_rounded,
                    color: Color(0xFF94A3B8),
                    size: 17,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LiveTranslatedText(
                action.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  color: const Color(0xFF172554),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              LiveTranslatedText(
                action.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  color: const Color(0xFF64748B),
                  fontSize: 10,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
