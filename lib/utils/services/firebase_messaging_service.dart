import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';

import 'local_notification_service.dart';

/// Service for handling Firebase Cloud Messaging (FCM) notifications
class FirebaseMessagingService {
  static final Logger _logger = Logger('FirebaseMessagingService');
  static final FirebaseMessagingService _instance = FirebaseMessagingService._();

  late final AndroidNotificationChannel _channel;
  late final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin;

  /// Singleton instance
  factory FirebaseMessagingService() => _instance;

  FirebaseMessagingService._();

  /// Initializes the core Firebase Messaging service without context
  Future<void> initializeWithoutContext() async {
    try {
      _logger.info('Initializing Firebase Messaging service (core)');

      // Initialize LocalNotificationService first
      await LocalNotificationService.initialize();

      await _requestPermission();
      await _loadFCM();
      _listenForTokenRefresh();
      _logger.info('Firebase Messaging core service initialized successfully');
    } catch (e, stackTrace) {
      _logger.severe('Failed to initialize Firebase Messaging core service', e, stackTrace);
      rethrow;
    }
  }

  /// Configures navigation listeners with context
  void configureNavigation(BuildContext context) {
    try {
      _listenFCM(context);
      LocalNotificationService.instance.configureStreams(context);
      _logger.info('Firebase Messaging navigation configured successfully');
    } catch (e, stackTrace) {
      _logger.severe('Failed to configure Firebase Messaging navigation', e, stackTrace);
    }
  }

  /// Initializes the Firebase Messaging service (for backward compatibility)
  Future<void> initialize(BuildContext context) async {
    await initializeWithoutContext();
    configureNavigation(context);
  }

  /// Requests notification permissions, including Android 13+ specific permissions
  Future<void> _requestPermission() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      // Handle Android 13+ notification permission
      if (!kIsWeb) {
        final androidPlugin = FlutterLocalNotificationsPlugin().resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        final granted = await androidPlugin?.requestNotificationsPermission();
        _logger.info('Android notification permission granted: $granted');
      }

      switch (settings.authorizationStatus) {
        case AuthorizationStatus.authorized:
          _logger.info('User granted permission');
          break;
        case AuthorizationStatus.provisional:
          _logger.info('User granted provisional permission');
          break;
        case AuthorizationStatus.denied:
          _logger.warning('User declined permission');
          break;
        case AuthorizationStatus.notDetermined:
          _logger.warning('User has not yet made a choice regarding permission');
          break;
        case AuthorizationStatus.deniedPermanently:
          _logger.warning('User denied permanently');
          break;
      }
    } catch (e, stackTrace) {
      _logger.severe('Failed to request notification permissions', e, stackTrace);
    }
  }

  /// Configures FCM listeners
  void _listenFCM(BuildContext context) {
    // Handle app opened from terminated state
    FirebaseMessaging.instance.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        _handleMessageNavigation(message, context);
      }
    });

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      try {
        _logger.info('Received foreground message: ${message.messageId ?? "unknown"}');
        LocalNotificationService.display(message);
      } catch (e, stackTrace) {
        _logger.severe('Failed to handle foreground message', e, stackTrace);
      }
    });

    // Handle app opened from background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleMessageNavigation(message, context);
    });
  }

  /// Listens for FCM token refresh events
  void _listenForTokenRefresh() {
    FirebaseMessaging.instance.onTokenRefresh
        .listen((String token) {
          _logger.info('FCM token refreshed: $token');
          // TODO: Send the new token to your server
        })
        .onError((e, stackTrace) {
          _logger.severe('Failed to handle token refresh', e, stackTrace);
        });
  }

  /// Handles navigation for a received message
  void _handleMessageNavigation(RemoteMessage message, BuildContext context) {
    try {
      final route = message.data['routes'] as String? ?? '/main';
      if (route.isNotEmpty) {
        context.go(route);
        _logger.info('Navigated to route: $route');
      } else {
        _logger.warning('No valid route found in message data');
      }
    } catch (e, stackTrace) {
      _logger.severe('Failed to navigate from message', e, stackTrace);
    }
  }

  /// Loads FCM configuration
  Future<void> _loadFCM() async {
    if (kIsWeb) {
      _logger.info('Skipping FCM configuration for web platform');
      return;
    }

    try {
      _channel = const AndroidNotificationChannel(
        'high_importance_channel',
        'High Importance Notifications',
        importance: Importance.max,
        enableVibration: true,
      );

      _flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

      // Create Android notification channel
      final androidPlugin = _flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(_channel);

      // Set foreground notification presentation options
      await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _logger.info('FCM configuration loaded successfully');
    } catch (e, stackTrace) {
      _logger.severe('Failed to load FCM configuration', e, stackTrace);
    }
  }

  /// Gets the FCM token for the device with retry logic
  Future<String?> getFCMToken({int retryCount = 3, Duration retryDelay = const Duration(seconds: 2)}) async {
    for (var attempt = 1; attempt <= retryCount; attempt++) {
      try {
        final token = await FirebaseMessaging.instance.getToken();
        _logger.info('Retrieved FCM token: $token');
        return token;
      } catch (e, stackTrace) {
        _logger.warning('Failed to get FCM token (attempt $attempt/$retryCount)', e, stackTrace);
        if (attempt < retryCount) {
          await Future.delayed(retryDelay);
        } else {
          _logger.severe('Exhausted retries for getting FCM token', e, stackTrace);
          return null;
        }
      }
    }
    return null;
  }

  /// Background message handler
  @pragma('vm:entry-point')
  static Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
    try {
      _logger.info('Handling background message: ${message.messageId ?? "unknown"}');
      await LocalNotificationService.display(message);
    } catch (e, stackTrace) {
      _logger.severe('Failed to handle background message', e, stackTrace);
    }
  }

  /// Cleans up resources
  void dispose() {
    _logger.info('Firebase Messaging service disposed');
  }
}
