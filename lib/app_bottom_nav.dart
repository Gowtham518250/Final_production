import 'live_translated_text.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'visual_widgets.dart';

/// Modern SaaS bottom navigation bar
/// 4 tabs: Home (0), Add Sale (1), Store (2), AI (3)
class AppBottomNav extends StatefulWidget {
  final int currentIndex;
  final Function(int) onTap;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  State<AppBottomNav> createState() => _AppBottomNavState();
}

class _AppBottomNavState extends State<AppBottomNav> {
  bool _isOwner = true;

  @override
  void initState() {
    super.initState();
    _checkRole();
  }

  Future<void> _checkRole() async {
    final prefs = await SharedPreferences.getInstance();
    final isStaff = prefs.getBool('is_staff_mode') ?? false;
    if (mounted) {
      setState(() {
        _isOwner = !isStaff;
      });
    }
  }

  void _handleRestrictedTap(int index) {
    // Staff can use Home (0) and Add Sale (1); Store (2) and AI (3) require owner access.
    if (!_isOwner && (index == 2 || index == 3)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.danger,
          content: Row(
            children: [
              Icon(Icons.lock, color: Colors.white),
              SizedBox(width: 8),
              Expanded(
                child: LiveTranslatedText(
                  'Access Denied: Owner Privileges Required',
                ),
              ),
            ],
          ),
        ),
      );
      return;
    }
    widget.onTap(index);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.border,
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: AppSpacing.paddingXs,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. HOME / DASHBOARD
              _ModernNavItem(
                icon: Icons.home_rounded,
                label: 'Home',
                isActive: widget.currentIndex == 0,
                activeColor: AppColors.upiBlue, // Blue
                semanticLabel: 'Navigate to Home Dashboard',
                onTap: () => _handleRestrictedTap(0),
              ),

              // 2. ADD SALE (Center - Prominent)
              _CenterActionButton(onTap: () => _handleRestrictedTap(1)),

              // 3. STORE / MODULES
              _ModernNavItem(
                icon: Icons.storefront_rounded,
                label: 'Store',
                isActive: widget.currentIndex == 2,
                activeColor: AppColors.kiranaAmber, // Amber
                semanticLabel: 'Navigate to Store and Modules',
                onTap: () => _handleRestrictedTap(2),
              ),

              // 4. AI CHATBOT
              _ModernNavItem(
                icon: Icons.smart_toy_rounded,
                label: 'AI',
                isActive: widget.currentIndex == 3,
                activeColor: AppColors.primary,
                semanticLabel: 'Navigate to AI Chatbot',
                onTap: () => _handleRestrictedTap(3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modern navigation item widget
class _ModernNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final Color activeColor;
  final VoidCallback onTap;
  final String? semanticLabel;

  const _ModernNavItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.activeColor,
    required this.onTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.input),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 32,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isActive
                        ? activeColor.withValues(alpha: 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadii.input),
                  ),
                  child: Icon(
                    icon,
                    color: isActive
                        ? activeColor
                        : AppColors.adaptiveTextSecondary(context),
                    size: 19,
                    semanticLabel: semanticLabel ?? 'Navigate to $label',
                  ),
                ),
                const SizedBox(height: 3),
                LiveTranslatedText(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    color: isActive
                        ? activeColor
                        : AppColors.adaptiveTextSecondary(context),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Center action button for Add Sale
class _CenterActionButton extends StatelessWidget {
  final VoidCallback onTap;

  const _CenterActionButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.input),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.brandEmerald,
                        AppColors.brandEmeraldLight,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(AppRadii.input),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x33059669),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: Colors.white,
                    size: 18,
                    semanticLabel: 'Add new sale',
                  ),
                ),
                const SizedBox(height: 3),
                LiveTranslatedText(
                  'Add',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandEmerald,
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
