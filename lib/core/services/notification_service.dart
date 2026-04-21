import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../constants/app_constants.dart';
import '../utils/logger.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    tz.initializeTimeZones();

    const AndroidInitializationSettings android =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: _onTap,
    );

    await _createChannels();
    AppLogger.i('Notifications initialized');
  }

  Future<void> _createChannels() async {
    final AndroidFlutterLocalNotificationsPlugin? androidImpl = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return;

    await androidImpl.createNotificationChannel(const AndroidNotificationChannel(
      AppConstants.alarmNotifChannelId,
      AppConstants.alarmNotifChannelName,
      description: 'Critical alarm notifications',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    ));
    await androidImpl.createNotificationChannel(const AndroidNotificationChannel(
      AppConstants.foregroundChannelId,
      AppConstants.foregroundChannelName,
      description: 'Ongoing alarm service',
      importance: Importance.low,
    ));
  }

  void _onTap(NotificationResponse response) {
    AppLogger.i('Notification tap payload=${response.payload}');
  }

  /// iOS local-notification fallback (used because iOS cannot guarantee a
  /// full-screen alarm activity from a killed state).
  Future<void> scheduleIosFallback({
    required int id,
    required DateTime when,
    required String title,
    required String body,
  }) async {
    final tz.TZDateTime scheduled = tz.TZDateTime.from(when, tz.local);
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      const NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          interruptionLevel: InterruptionLevel.timeSensitive,
          sound: 'alarm.caf',
        ),
      ),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dateAndTime,
    );
  }

  Future<void> cancel(int id) => _plugin.cancel(id);
  Future<void> cancelAll() => _plugin.cancelAll();
}
