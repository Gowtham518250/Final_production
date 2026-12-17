import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'api_client.dart'; // To get the auth token

// Top-level background message handler
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // If you're going to use other Firebase services in the background, such as Firestore,
  // make sure you call `Firebase.initializeApp()` before using other Firebase services.
  if (kDebugMode) debugPrint("Handling a background message: ${message.messageId}");
}

class PushNotificationService {
  static final FirebaseMessaging _firebaseMessaging =
      FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    // 1. Request permissions for iOS and Android 13+
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: true,
      provisional: false,
      sound: true,
    );

    if (kDebugMode)
      debugPrint('User granted permission: ${settings.authorizationStatus}');

    if (settings.authorizationStatus != AuthorizationStatus.authorized) {
      return;
    }

    // 2. Set up background handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // 3. Set up foreground notification presentation (local notifications)
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // Use the new DarwinInitializationSettings instead of IOSInitializationSettings
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings();

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsIOS,
        );

    await _localNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (kDebugMode)
          debugPrint("Notification clicked! Payload: ${response.payload}");
        // The owner can open the durable inbox from the dashboard bell.
      },
    );

    // Register the channel before a background FCM message arrives. Android
    // otherwise may fall back to a default channel for remote notifications.
    await _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            'high_importance_channel',
            'High Importance Notifications',
            description: 'Important Retail Mind order, payment and stock alerts.',
            importance: Importance.max,
            playSound: true,
          ),
        );

    // 4. Listen for foreground messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (kDebugMode) debugPrint('Got a message whilst in the foreground!');
      if (kDebugMode) debugPrint('Message data: ${message.data}');

      if (message.notification != null) {
        if (kDebugMode)
          debugPrint(
            'Message also contained a notification: ${message.notification}',
          );
        _showLocalNotification(message);
      }
    });

    // 5. Attempt registration now. The owner dashboard retries this after
    // login in case Firebase initialized before an authenticated session existed.
    await registerCurrentToken();

    // 6. Listen for token refreshes
    _firebaseMessaging.onTokenRefresh.listen((newToken) {
      registerTokenWithBackend(newToken);
    });
  }

  static Future<void> _showLocalNotification(RemoteMessage message) async {
    // High importance channel for Android to ensure it pops up (heads-up)
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'high_importance_channel', // id
      'High Importance Notifications', // title
      description:
          'This channel is used for important notifications.', // description
      importance: Importance.max,
      playSound: true,
    );

    await _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    AndroidNotificationDetails androidNotificationDetails =
        AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        );

    NotificationDetails notificationDetails = NotificationDetails(
      android: androidNotificationDetails,
      iOS: const DarwinNotificationDetails(
        presentSound: true,
        presentAlert: true,
        presentBadge: true,
      ),
    );

    final stableNotificationId =
        int.tryParse(message.data['notification_id']?.toString() ?? '') ??
        message.hashCode;
    await _localNotificationsPlugin.show(
      stableNotificationId,
      message.notification?.title,
      message.notification?.body,
      notificationDetails,
      payload: jsonEncode(message.data),
    );
  }

  static Future<void> registerCurrentToken() async {
    try {
      final token = await _firebaseMessaging.getToken();
      if (token == null || token.trim().isEmpty) return;
      await registerTokenWithBackend(token);
    } catch (e) {
      if (kDebugMode) debugPrint("Error refreshing FCM token registration: $e");
    }
  }

  static Future<void> registerTokenWithBackend(String token) async {
    try {
      final response = await ApiClient.postJson(
        '/auth/fcm-token',
        {'fcm_token': token},
      );

      if (response.statusCode == 200) {
        if (kDebugMode) debugPrint("FCM token registered with backend successfully");
      } else if (kDebugMode) {
        debugPrint(
          "FCM token registration returned status ${response.statusCode}",
        );
      }
    } catch (e) {
      if (kDebugMode) debugPrint("Error sending FCM token to backend: $e");
    }
  }
}
