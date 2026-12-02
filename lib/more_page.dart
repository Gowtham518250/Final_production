import 'package:flutter/material.dart';

import 'core/config/dev_tools.dart';
import 'widgets/rm/rm_components.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  static const _groups = <(String, List<_MoreItem>)>[
    (
      'Sales & Money',
      [
        _MoreItem(
          'Bills',
          'Bills, receipts and invoice documents',
          Icons.receipt_long_outlined,
          '/bills',
        ),
        _MoreItem(
          'Transactions',
          'Payments and account movements',
          Icons.sync_alt_outlined,
          '/recent-transactions',
        ),
        _MoreItem(
          'Expenses',
          'Record shop expenses',
          Icons.payments_outlined,
          '/expense',
        ),
        _MoreItem(
          'Day closing',
          'Review and close today',
          Icons.event_available_outlined,
          '/closing',
        ),
        _MoreItem(
          'Profit and loss',
          'Understand shop performance',
          Icons.trending_up_outlined,
          '/profit-loss',
        ),
      ],
    ),
    (
      'GST & Accounts',
      [
        _MoreItem(
          'GST filing',
          'Prepare GST reports',
          Icons.description_outlined,
          '/gst-filing',
        ),
        _MoreItem(
          'Bank reconciliation',
          'Match bank entries',
          Icons.account_balance_outlined,
          '/bank-recon',
        ),
      ],
    ),
    (
      'Customers & Growth',
      [
        _MoreItem(
          'Loyalty',
          'Customer loyalty programs',
          Icons.loyalty_outlined,
          '/loyalty',
        ),
        _MoreItem(
          'Gift cards',
          'Issue and redeem gift cards',
          Icons.card_giftcard_outlined,
          '/gift-cards',
        ),
        _MoreItem(
          'Offers',
          'Schemes and promotions',
          Icons.local_offer_outlined,
          '/schemes',
        ),
        _MoreItem(
          'Marketing',
          'Customer marketing tools',
          Icons.campaign_outlined,
          '/marketing',
        ),
      ],
    ),
    (
      'Online',
      [
        _MoreItem(
          'Online store',
          'Manage your storefront',
          Icons.storefront_outlined,
          '/online-store',
        ),
        _MoreItem(
          'Orders',
          'Customer website orders',
          Icons.shopping_bag_outlined,
          '/online-orders',
        ),
        _MoreItem(
          'WhatsApp orders',
          'Orders received on WhatsApp',
          Icons.chat_outlined,
          '/whatsapp-orders',
        ),
        _MoreItem(
          'Store QR',
          'Share and print shop QR',
          Icons.qr_code_2_outlined,
          '/online-store-qr',
        ),
      ],
    ),
    (
      'Staff',
      [
        _MoreItem(
          'Workers',
          'Manage shop workers',
          Icons.badge_outlined,
          '/worker-management',
        ),
        _MoreItem(
          'Attendance',
          'Sessions and shifts',
          Icons.fact_check_outlined,
          '/attendance',
        ),
        _MoreItem(
          'Commission',
          'Worker commission',
          Icons.percent_outlined,
          '/commission',
        ),
      ],
    ),
    (
      'Shop settings',
      [
        _MoreItem(
          'Shop profile',
          'Shop name and contact details',
          Icons.store_outlined,
          '/shop-profile',
        ),
        _MoreItem(
          'Printer',
          'Receipt printer setup',
          Icons.print_outlined,
          '/printer-settings',
        ),
        _MoreItem(
          'Language',
          'App language',
          Icons.language_outlined,
          '/language-selection',
        ),
        _MoreItem(
          'Backup and restore',
          'Protect shop data',
          Icons.backup_outlined,
          '/data-upload',
        ),
        _MoreItem(
          'Data protection',
          'Privacy and account data',
          Icons.security_outlined,
          '/data-protection',
        ),
        _MoreItem(
          'Modules',
          'Enable or hide advanced modules',
          Icons.tune_outlined,
          '/system-mgmt',
        ),
        _MoreItem('App version', 'Retail Mind 1.0.1', Icons.info_outline, ''),
      ],
    ),
    (
      'Help & Legal',
      [
        _MoreItem(
          'Help',
          'Help and support',
          Icons.help_outline,
          '/chatbot-help',
        ),
        _MoreItem(
          'Ask Retail Mind',
          'Ask about your shop',
          Icons.psychology_outlined,
          '/query',
        ),
        _MoreItem(
          'Privacy',
          'Privacy policy',
          Icons.policy_outlined,
          '/privacy-policy',
        ),
        _MoreItem('Terms', 'Terms of service', Icons.gavel_outlined, '/terms'),
        _MoreItem(
          'Delete account',
          'Delete this account and data',
          Icons.delete_outline,
          '/delete-account',
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) => RmScaffold(
    appBar: const RmAppBar(title: 'More'),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final (title, items) in _groups) ...[
          RmSectionHeader(title: title),
          RmCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  RmListTile(
                    title: items[i].title,
                    subtitle: items[i].subtitle,
                    leading: Icon(items[i].icon, size: 24),
                    onTap: items[i].route.isEmpty
                        ? null
                        : items[i].route == '/system-mgmt' &&
                              !DevTools.isAvailable
                        ? null
                        : () => Navigator.pushNamed(context, items[i].route),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

class _MoreItem {
  const _MoreItem(this.title, this.subtitle, this.icon, this.route);

  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
}
