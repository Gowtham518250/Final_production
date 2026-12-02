import 'package:flutter/material.dart';

enum RetailMindRole { owner, worker, customer }

class RoleDestination {
  const RoleDestination({
    required this.label,
    required this.icon,
    this.selectedIcon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final String route;
}

abstract final class RoleDestinations {
  static const owner = <RoleDestination>[
    RoleDestination(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      route: '/dashboard',
    ),
    RoleDestination(
      label: 'Billing',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
      route: '/sales-entry',
    ),
    RoleDestination(
      label: 'Khata',
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet_rounded,
      route: '/khata',
    ),
    RoleDestination(
      label: 'Stock',
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2_rounded,
      route: '/inventory',
    ),
    RoleDestination(
      label: 'More',
      icon: Icons.more_horiz,
      selectedIcon: Icons.more_horiz,
      route: '/more',
    ),
  ];

  static const worker = <RoleDestination>[
    RoleDestination(
      label: 'Billing',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
      route: '/sales-entry',
    ),
    RoleDestination(
      label: 'Attendance',
      icon: Icons.fact_check_outlined,
      selectedIcon: Icons.fact_check_rounded,
      route: '/attendance',
    ),
    RoleDestination(
      label: 'Stock',
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2_rounded,
      route: '/inventory',
    ),
  ];

  static const customer = <RoleDestination>[
    RoleDestination(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      route: '/customer-home',
    ),
    RoleDestination(
      label: 'Search',
      icon: Icons.search_outlined,
      selectedIcon: Icons.search_rounded,
      route: '/customer-marketplace',
    ),
    RoleDestination(
      label: 'Cart',
      icon: Icons.shopping_cart_outlined,
      selectedIcon: Icons.shopping_cart_rounded,
      route: '/customer-cart',
    ),
    RoleDestination(
      label: 'Orders',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
      route: '/customer-orders',
    ),
    RoleDestination(
      label: 'Account',
      icon: Icons.person_outline,
      selectedIcon: Icons.person_rounded,
      route: '/customer-login',
    ),
  ];

  static List<RoleDestination> forRole(RetailMindRole role) => switch (role) {
    RetailMindRole.owner => owner,
    RetailMindRole.worker => worker,
    RetailMindRole.customer => customer,
  };
}
