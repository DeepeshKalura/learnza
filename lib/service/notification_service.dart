import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../utils/logger.dart';
import 'local_database_service.dart';

/// Top-level handler for background messages (required by FCM)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  log.i('Background message received: ${message.messageId}');
}

/// Service for handling FCM push notifications
class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final FirebaseFirestore _firestore;

  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;

  /// Set this when user opens a chat to prevent notification spam
  String? currentChatId;

  NotificationService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Initialize notification service
  Future<void> initialize() async {
    // Set up background handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Initialize local notifications for foreground
    await _initializeLocalNotifications();

    // Request permissions
    await _requestPermissions();

    // Setup foreground message handler
    _foregroundSubscription = FirebaseMessaging.onMessage.listen(
      (message) => unawaited(_handleForegroundMessage(message)),
    );

    log.i('NotificationService initialized');
  }

  Future<void> _initializeLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      settings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Create notification channel for Android (kIsWeb short-circuits
    // before Platform is evaluated - dart:io Platform throws on web)
    if (!kIsWeb && Platform.isAndroid) {
      const channel = AndroidNotificationChannel(
        'chat_messages',
        'Chat Messages',
        description: 'Notifications for new chat messages',
        importance: Importance.high,
      );

      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);
    }
  }

  Future<void> _requestPermissions() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    log.i('Notification permission status: ${settings.authorizationStatus}');
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    log.i('Foreground message: ${message.notification?.title}');

    // Belt-and-braces for persisted-session cold starts (no login gate
    // runs): never throws, fail-open. Primary off-switch is token
    // removal; tray-delivered background pushes can't be gated here.
    if (!await LocalDatabaseService.instance.areNotificationsEnabled()) {
      log.d('Skipping foreground notification: disabled on this device');
      return;
    }

    // Get the incoming chat/group ID
    final incomingChatId =
        message.data['chatRoomId'] ?? message.data['groupId'];

    // Don't show notification if user is already in that chat
    if (incomingChatId != null && incomingChatId == currentChatId) {
      log.d('Skipping notification - user is already in chat: $incomingChatId');
      return;
    }

    final notification = message.notification;
    if (notification != null) {
      _showLocalNotification(
        title: notification.title ?? 'New Message',
        body: notification.body ?? '',
        payload: incomingChatId,
      );
    }
  }

  Future<void> _showLocalNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'chat_messages',
      'Chat Messages',
      channelDescription: 'Notifications for new chat messages',
      importance: Importance.high,
      priority: Priority.high,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      details,
      payload: payload,
    );
  }

  void _onNotificationTapped(NotificationResponse response) {
    log.i('Notification tapped: ${response.payload}');
    // Navigation can be handled via a callback or stream
  }

  /// Get current FCM token and save to Firestore
  Future<String?> getAndSaveToken(String userId) async {
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        await _saveTokenToFirestore(userId, token);
        _listenForTokenRefresh(userId);
      }
      return token;
    } catch (e) {
      log.e('Failed to get FCM token', error: e);
      return null;
    }
  }

  Future<void> _saveTokenToFirestore(String userId, String token) async {
    await _firestore.collection('users').doc(userId).update({
      'fcmTokens': FieldValue.arrayUnion([token]),
    });
    log.i('FCM token saved for user: $userId');
  }

  void _listenForTokenRefresh(String userId) {
    _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = _messaging.onTokenRefresh.listen((newToken) {
      _saveTokenToFirestore(userId, newToken);
    });
  }

  /// Remove token on logout
  Future<void> removeToken(String userId) async {
    // Cancel first: otherwise a token refresh after logout still fires
    // the closure capturing the previous user id and writes the new
    // token onto the logged-out user's document. Re-login re-creates
    // the subscription via getAndSaveToken -> _listenForTokenRefresh.
    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        await _firestore.collection('users').doc(userId).update({
          'fcmTokens': FieldValue.arrayRemove([token]),
        });
        log.i('FCM token removed for user: $userId');
      }
    } catch (e) {
      log.e('Failed to remove FCM token', error: e);
    }
  }

  /// Cleanup resources
  void dispose() {
    _foregroundSubscription?.cancel();
    _tokenRefreshSubscription?.cancel();
  }
}
