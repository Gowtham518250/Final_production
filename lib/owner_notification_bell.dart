import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'api_client.dart';
import 'owner_notification_page.dart';

class OwnerNotificationBell extends StatefulWidget {
  const OwnerNotificationBell({super.key});

  @override
  State<OwnerNotificationBell> createState() => _OwnerNotificationBellState();
}

class _OwnerNotificationBellState extends State<OwnerNotificationBell> {
  int _unreadCount = 0;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadUnreadCount();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => _loadUnreadCount(),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadUnreadCount() async {
    try {
      final response = await ApiClient.getJson(
        '/api/notifications?limit=1',
      );
      if (response.statusCode != 200) return;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return;
      final count = (decoded['unread_count'] as num?)?.toInt() ?? 0;
      if (!mounted || count == _unreadCount) return;
      setState(() => _unreadCount = count < 0 ? 0 : count);
    } catch (_) {
      // The notification bell is supplementary; network failure must not
      // interrupt dashboard startup or navigation.
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const OwnerNotificationPage(),
      ),
    );
    if (mounted) await _loadUnreadCount();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Notifications',
      onPressed: _openNotifications,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(
            Icons.notifications_none_rounded,
            color: Colors.white,
            size: 24,
          ),
          if (_unreadCount > 0)
            Positioned(
              right: -7,
              top: -6,
              child: Container(
                constraints: const BoxConstraints(
                  minWidth: 17,
                  minHeight: 17,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF102A50), width: 1.5),
                ),
                child: Text(
                  _unreadCount > 99 ? '99+' : '$_unreadCount',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
