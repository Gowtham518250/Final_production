import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'api_client.dart';
import 'live_translated_text.dart';

class OwnerNotificationPage extends StatefulWidget {
  const OwnerNotificationPage({super.key});

  @override
  State<OwnerNotificationPage> createState() => _OwnerNotificationPageState();
}

class _OwnerNotificationPageState extends State<OwnerNotificationPage> {
  final List<Map<String, dynamic>> _items = [];
  int _unreadCount = 0;
  int? _nextBeforeId;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications({bool append = false}) async {
    if (append) {
      if (_loadingMore || _nextBeforeId == null) return;
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final query = <String, String>{
        'limit': '50',
        if (append && _nextBeforeId != null)
          'before_id': _nextBeforeId.toString(),
      };
      final path = Uri(path: '/api/notifications', queryParameters: query)
          .toString();
      final response = await ApiClient.getJson(path);

      if (response.statusCode != 200) {
        throw Exception('Unable to load notifications (${response.statusCode}).');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid notifications response.');
      }

      final rawItems = decoded['items'];
      final items = rawItems is List
          ? rawItems
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
          : <Map<String, dynamic>>[];

      if (!mounted) return;
      setState(() {
        if (append) {
          _items.addAll(items);
        } else {
          _items
            ..clear()
            ..addAll(items);
        }
        _unreadCount = (decoded['unread_count'] as num?)?.toInt() ?? 0;
        _nextBeforeId = (decoded['next_before_id'] as num?)?.toInt();
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _markRead(Map<String, dynamic> item) async {
    if (item['is_read'] == true) return;
    final id = (item['id'] as num?)?.toInt();
    if (id == null) return;

    try {
      final response = await ApiClient.patchJson(
        '/api/notifications/$id/read',
        const <String, dynamic>{},
      );
      if (response.statusCode != 200) {
        throw Exception('Unable to update this notification.');
      }
      if (!mounted) return;
      setState(() {
        item['is_read'] = true;
        if (_unreadCount > 0) _unreadCount -= 1;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _markAllRead() async {
    if (_unreadCount == 0) return;
    try {
      final response = await ApiClient.postJson(
        '/api/notifications/read-all',
        const <String, dynamic>{},
      );
      if (response.statusCode != 200) {
        throw Exception('Unable to mark notifications as read.');
      }
      if (!mounted) return;
      setState(() {
        _unreadCount = 0;
        for (final item in _items) {
          item['is_read'] = true;
        }
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'NEW_ORDER':
        return Icons.shopping_bag_outlined;
      case 'PAYMENT_RECEIVED':
      case 'INVOICE_PAYMENT':
        return Icons.payments_outlined;
      case 'INVOICE_CREATED':
        return Icons.receipt_long_outlined;
      case 'LOW_STOCK':
        return Icons.inventory_2_outlined;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'NEW_ORDER':
        return const Color(0xFF2563EB);
      case 'PAYMENT_RECEIVED':
      case 'INVOICE_PAYMENT':
        return const Color(0xFF059669);
      case 'INVOICE_CREATED':
        return const Color(0xFF7C3AED);
      case 'LOW_STOCK':
        return const Color(0xFFD97706);
      default:
        return const Color(0xFF64748B);
    }
  }

  String _formatDate(dynamic value) {
    if (value is! String || value.isEmpty) return '';
    final date = DateTime.tryParse(value)?.toLocal();
    if (date == null) return '';
    return DateFormat('dd MMM, h:mm a').format(date);
  }

  Widget _buildNotificationTile(Map<String, dynamic> item) {
    final type = (item['type'] ?? '').toString();
    final color = _colorFor(type);
    final isRead = item['is_read'] == true;
    final isResolved = item['is_resolved'] == true;
    final title = (item['title'] ?? 'Notification').toString();
    final body = (item['body'] ?? '').toString();
    final date = _formatDate(item['created_at']);

    return Material(
      color: isRead ? Colors.white : const Color(0xFFF8FAFF),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _markRead(item),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isRead
                  ? const Color(0xFFE5E7EB)
                  : const Color(0xFFBFDBFE),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(_iconFor(type), color: color, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight:
                                  isRead ? FontWeight.w600 : FontWeight.w800,
                              color: const Color(0xFF111827),
                            ),
                          ),
                        ),
                        if (!isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFF2563EB),
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      body,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (date.isNotEmpty)
                          Text(
                            date,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                        if (isResolved) ...[
                          const SizedBox(width: 10),
                          const Text(
                            'Resolved',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF059669),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (!isRead)
                          const Text(
                            'Tap to mark read',
                            style: TextStyle(
                              fontSize: 10,
                              color: Color(0xFF64748B),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 38,
                color: Color(0xFF94A3B8),
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _loadNotifications,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadNotifications,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 130),
            Icon(
              Icons.notifications_none_rounded,
              size: 54,
              color: Color(0xFFCBD5E1),
            ),
            SizedBox(height: 16),
            Center(
              child: Text(
                'You are all caught up',
                style: TextStyle(
                  color: Color(0xFF475569),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(height: 7),
            Center(
              child: Text(
                'New orders, payments and stock alerts will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadNotifications,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        itemCount: _items.length + (_nextBeforeId != null ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Center(
                child: TextButton(
                  onPressed: _loadingMore
                      ? null
                      : () => _loadNotifications(append: true),
                  child: _loadingMore
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Load older notifications'),
                ),
              ),
            );
          }
          return _buildNotificationTile(_items[index]);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF102A50),
        foregroundColor: Colors.white,
        title: const LiveTranslatedText(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (_unreadCount > 0)
            TextButton(
              onPressed: _markAllRead,
              child: const Text(
                'Mark all read',
                style: TextStyle(color: Colors.white),
              ),
            ),
          IconButton(
            tooltip: 'Refresh notifications',
            onPressed: _loading ? null : _loadNotifications,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 15, 18, 15),
            color: Colors.white,
            child: Row(
              children: [
                const Icon(
                  Icons.mark_email_unread_outlined,
                  color: Color(0xFF2563EB),
                  size: 20,
                ),
                const SizedBox(width: 9),
                Text(
                  _unreadCount == 1
                      ? '1 unread notification'
                      : '$_unreadCount unread notifications',
                  style: const TextStyle(
                    color: Color(0xFF334155),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }
}
