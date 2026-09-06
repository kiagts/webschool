import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

/// Service for handling local notifications with Firebase integration
class LocalNotificationService {
  static final Logger _logger = Logger('LocalNotificationService');
  static final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();
  static bool _isInitialized = false; // Flag to prevent reinitialization

  // Constants
  static const String _channelId = 'high_importance_channel';
  static const String _channelName = 'High Importance Notifications';
  static const String _iconName = '@mipmap/launcher_icon';
  static const String urlLaunchActionId = 'id_1';
  static const String navigationActionId = 'id_3';

  // Stream controllers
  static final StreamController<ReceivedNotification> didReceiveLocalNotificationStream = StreamController<ReceivedNotification>.broadcast();
  static final StreamController<String?> selectNotificationStream = StreamController<String?>.broadcast();

  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  /// Initializes the notification service
  static Future<void> initialize() async {
    if (_isInitialized) {
      _logger.info('LocalNotificationService already initialized');
      return;
    }

    try {
      tz.initializeTimeZones();

      const initializationSettings = InitializationSettings(
        android: AndroidInitializationSettings(_iconName),
      );

      await _notificationsPlugin.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
        onDidReceiveBackgroundNotificationResponse: _notificationTapBackground,
      );

      await _createNotificationChannel();
      _isInitialized = true; // Set flag after successful initialization
      _logger.info('Notification service initialized successfully');
    } catch (e, stackTrace) {
      _logger.severe('Failed to initialize notification service', e, stackTrace);
      rethrow;
    }
  }

  /// Creates the notification channel for Android
  static Future<void> _createNotificationChannel() async {
    try {
      final androidPlugin = _notificationsPlugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          importance: Importance.max,
        ),
      );
    } catch (e, stackTrace) {
      _logger.warning('Failed to create notification channel', e, stackTrace);
    }
  }

  /// Handles background notification tap
  @pragma('vm:entry-point')
  static void _notificationTapBackground(NotificationResponse response) {
    _logger.info(
      'Background notification tapped: ${response.id}, '
      'action: ${response.actionId}, payload: ${response.payload}',
    );

    if (response.input?.isNotEmpty ?? false) {
      _logger.info('Notification action tapped with input: ${response.input}');
    }
  }

  /// Handles notification response
  static void _handleNotificationResponse(NotificationResponse response) {
    try {
      switch (response.notificationResponseType) {
        case NotificationResponseType.selectedNotification:
          selectNotificationStream.add(response.payload);
          break;
        case NotificationResponseType.selectedNotificationAction:
          if (response.actionId == navigationActionId) {
            selectNotificationStream.add(response.payload);
          }
          break;
        case NotificationResponseType.notificationDismissed:
          // Tambahkan case ini agar exhaustive.
          // Anda bisa membiarkannya kosong dengan break, atau menambahkan log.
          _logger.info('Notification dismissed: ${response.id}');
          break;
      }
    } catch (e, stackTrace) {
      _logger.warning('Failed to handle notification response', e, stackTrace);
    }
  }

  /// Configures notification stream listeners with GoRouter
  void configureStreams(BuildContext context) {
    try {
      didReceiveLocalNotificationStream.stream.listen((ReceivedNotification notification) async {
        _logger.info('Received notification: ${notification.id}');
      });

      selectNotificationStream.stream.listen((String? payload) async {
        if (payload == null) return;

        try {
          final payloadMessage = Note.fromJsonString(payload);
          context.go(payloadMessage.route);
          _logger.info('Navigated to route: ${payloadMessage.route}');
        } catch (e, stackTrace) {
          _logger.warning('Failed to process notification payload', e, stackTrace);
        }
      });
    } catch (e, stackTrace) {
      _logger.severe('Failed to configure streams', e, stackTrace);
    }
  }

  /// Checks for background notifications
  static Future<void> getBackgroundNotification(BuildContext context) async {
    try {
      final notificationAppLaunchDetails = await _notificationsPlugin.getNotificationAppLaunchDetails();
      if (notificationAppLaunchDetails?.didNotificationLaunchApp ?? false) {
        final payload = notificationAppLaunchDetails!.notificationResponse?.payload;
        if (payload != null) {
          final payloadMessage = Note.fromJsonString(payload);
          context.go(payloadMessage.route);
          _logger.info('Background navigation to route: ${payloadMessage.route}');
        }
      }
    } catch (e, stackTrace) {
      _logger.severe('Failed to handle background notification', e, stackTrace);
    }
  }

  /// Fetches image bytes from URL
  static Future<Uint8List?> _getByteArrayFromUrl(String url) async {
    if (url.isEmpty) return null;

    try {
      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
      _logger.warning('Failed to fetch image from $url: Status ${response.statusCode}');
      return null;
    } catch (e, stackTrace) {
      _logger.warning('Error fetching image from $url', e, stackTrace);
      return null;
    }
  }

  /// Displays immediate notification
  static Future<void> display(RemoteMessage message) async {
    try {
      await _showNotification(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title: message.data['title'] ?? message.notification?.title ?? 'New Notification',
        body: message.data['body'] ?? message.notification?.body ?? 'Open App to show the notification',
        data: message.data,
        bigPictureUrl: message.data['bigPictureUrl'],
        largeIconUrl: message.data['largeIconUrl'],
      );
    } catch (e, stackTrace) {
      _logger.severe('Failed to display notification', e, stackTrace);
    }
  }

  /// Schedules a notification for future display
  static Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required Map<String, dynamic> data,
    required DateTime scheduledTime,
    String? largeIconUrl,
    String? bigPictureUrl,
  }) async {
    if (scheduledTime.isBefore(DateTime.now())) {
      _logger.warning('Cannot schedule notification in the past');
      return;
    }

    try {
      await _showNotification(
        id: id,
        title: title,
        body: body,
        data: data,
        bigPictureUrl: bigPictureUrl,
        largeIconUrl: largeIconUrl,
        scheduledTime: scheduledTime,
      );
    } catch (e, stackTrace) {
      _logger.severe('Failed to schedule notification', e, stackTrace);
    }
  }

  /// Cancels a scheduled notification
  static Future<void> cancelNotification(int id) async {
    try {
      await _notificationsPlugin.cancel(id: id);
      _logger.info('Cancelled notification with id: $id');
    } catch (e, stackTrace) {
      _logger.warning('Failed to cancel notification $id', e, stackTrace);
    }
  }

  /// Cancels all notifications
  static Future<void> cancelAllNotifications() async {
    try {
      await _notificationsPlugin.cancelAll();
      _logger.info('Cancelled all notifications');
    } catch (e, stackTrace) {
      _logger.warning('Failed to cancel all notifications', e, stackTrace);
    }
  }

  /// Core notification display logic
  static Future<void> _showNotification({
    required int id,
    required String title,
    required String body,
    required Map<String, dynamic> data,
    String? largeIconUrl,
    String? bigPictureUrl,
    DateTime? scheduledTime,
  }) async {
    final payloadData = Note(route: data["routes"] ?? AppUrl.home, data: data);
    final payloadDataJsonString = payloadData.toJsonString();

    final largeIcon = largeIconUrl != null ? await _getByteArrayFromUrl(largeIconUrl) : null;
    final bigPicture = bigPictureUrl != null ? await _getByteArrayFromUrl(bigPictureUrl) : null;

    final notificationDetails = _createNotificationDetails(
      largeIcon: largeIcon != null ? ByteArrayAndroidBitmap(largeIcon) : null,
      bigPicture: bigPicture != null ? ByteArrayAndroidBitmap(bigPicture) : null,
      title: title,
      body: body,
    );

    if (scheduledTime != null) {
      await _notificationsPlugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(scheduledTime, tz.local),
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payloadDataJsonString,
      );
      _logger.info('Scheduled notification $id for ${scheduledTime.toIso8601String()}');
    } else {
      await _notificationsPlugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: payloadDataJsonString,
      );
      _logger.info('Displayed notification $id');
    }
  }

  /// Creates notification details with appropriate styling
  static NotificationDetails _createNotificationDetails({
    ByteArrayAndroidBitmap? largeIcon,
    ByteArrayAndroidBitmap? bigPicture,
    required String title,
    required String body,
  }) {
    if (bigPicture != null) {
      final style = BigPictureStyleInformation(
        bigPicture,
        contentTitle: title,
        htmlFormatContentTitle: true,
        summaryText: body,
        htmlFormatSummaryText: true,
      );

      return NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.max,
          priority: Priority.high,
          styleInformation: style,
          largeIcon: largeIcon,
        ),
      );
    }

    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        importance: Importance.max,
        priority: Priority.high,
        largeIcon: largeIcon,
      ),
    );
  }

  /// Cleans up resources
  void dispose() {
    didReceiveLocalNotificationStream.close();
    selectNotificationStream.close();
    _logger.info('Notification service disposed');
  }
}

/// Represents a notification payload
class Note {
  final String route;
  final Map data;

  Note({required this.route, required this.data});

  factory Note.fromJsonString(String str) => Note._fromJson(jsonDecode(str) as Map<String, dynamic>);
  String toJsonString() => jsonEncode(_toJson());

  factory Note._fromJson(Map<String, dynamic> json) => Note(
    route: json['route'] as String? ?? AppUrl.home,
    data: json['data'] as Map? ?? {},
  );

  Map<String, dynamic> _toJson() => {
    'route': route,
    'data': data,
  };
}

/// Represents a received notification
class ReceivedNotification {
  final int id;
  final String? title;
  final String? body;
  final String? payload;

  ReceivedNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.payload,
  });
}
