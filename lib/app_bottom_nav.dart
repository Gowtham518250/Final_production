import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/navigation/role_destinations.dart';
import 'app_localizations.dart';

class AppBottomNav extends StatefulWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  State<AppBottomNav> createState() => _AppBottomNavState();
}

class _AppBottomNavState extends State<AppBottomNav> {
  RetailMindRole _role = RetailMindRole.owner;

  @override
  void initState() {
    super.initState();
    _loadRole();
  }

  Future<void> _loadRole() async {
    final prefs = await SharedPreferences.getInstance();
    final staff = prefs.getBool('is_staff_mode') ?? false;
    if (!mounted) return;
    setState(() {
      _role = staff ? RetailMindRole.worker : RetailMindRole.owner;
    });
  }

  @override
  Widget build(BuildContext context) {
    final destinations = RoleDestinations.forRole(_role);
    final selectedIndex = widget.currentIndex.clamp(0, destinations.length - 1);
    final localizations = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: NavigationBar(
        height: 72,
        elevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        selectedIndex: selectedIndex,
        onDestinationSelected: widget.onTap,
        destinations: [
          for (final destination in destinations)
            NavigationDestination(
              icon: Icon(destination.icon, size: 24),
              selectedIcon: Icon(
                destination.selectedIcon ?? destination.icon,
                size: 24,
              ),
              label: localizations.translate(destination.label),
            ),
        ],
      ),
    );
  }
}
