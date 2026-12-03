import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../core/config/api_config.dart';
import '../core/services/http_service.dart';
import '../core/services/storage_service.dart';

/// Top-level background message handler required by FirebaseMessaging
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Handling background message: ${message.messageId}');
}

class FCMService {
  static FCMService? _instance;
  FCMService._();
  static FCMService get instance => _instance ??= FCMService._();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  String? _fcmToken;
  String? get fcmToken => _fcmToken;

  final StreamController<RemoteMessage> _foregroundMessageController =
      StreamController<RemoteMessage>.broadcast();
  Stream<RemoteMessage> get onForegroundMessage => _foregroundMessageController.stream;

  final StreamController<RemoteMessage> _messageOpenedAppController =
      StreamController<RemoteMessage>.broadcast();
  Stream<RemoteMessage> get onMessageOpenedApp => _messageOpenedAppController.stream;

  Future<void> init() async {
    try {
      // Set background handler
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      // Request notification permissions (required on iOS and Android 13+)
      final NotificationSettings settings = await _fcm.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      debugPrint('FCM Authorization status: ${settings.authorizationStatus}');

      // Get FCM device token
      _fcmToken = await _fcm.getToken();
      debugPrint('FCM Device Token: $_fcmToken');

      if (_fcmToken != null && StorageService.isLoggedIn()) {
        await registerDeviceToken(_fcmToken!);
      }

      // Listen for token refresh
      _fcm.onTokenRefresh.listen((newToken) {
        _fcmToken = newToken;
        if (StorageService.isLoggedIn()) {
          registerDeviceToken(newToken);
        }
      });

      // Handle foreground messages
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint('FCM Foreground message: ${message.notification?.title}');
        _foregroundMessageController.add(message);
      });

      // Handle notification opened from background
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        debugPrint('FCM Message opened app: ${message.data}');
        _messageOpenedAppController.add(message);
      });

      // Check cold-start notification
      final initialMessage = await _fcm.getInitialMessage();
      if (initialMessage != null) {
        debugPrint('FCM Initial message: ${initialMessage.data}');
        _messageOpenedAppController.add(initialMessage);
      }

    } catch (e) {
      debugPrint('Failed to initialize FCMService: $e');
    }
  }

  /// Register current device token with Django backend
  Future<bool> registerDeviceToken([String? tokenToRegister]) async {
    final token = tokenToRegister ?? _fcmToken;
    if (token == null) return false;

    try {
      final deviceType = Platform.isIOS ? 'ios' : 'android';
      final response = await HttpService.post(
        ApiConfig.registerDevice,
        body: {
          'token': token,
          'device_type': deviceType,
        },
      );

      return !response.containsKey('error');
    } catch (e) {
      debugPrint('Error registering device token with backend: $e');
      return false;
    }
  }

  /// Unregister device token on logout
  Future<void> unregisterDeviceToken() async {
    if (_fcmToken == null) return;
    try {
      await HttpService.delete(
        ApiConfig.registerDevice,
        body: {'token': _fcmToken},
      );
    } catch (e) {
      debugPrint('Error unregistering device token: $e');
    }
  }

  void dispose() {
    _foregroundMessageController.close();
    _messageOpenedAppController.close();
  }
}
