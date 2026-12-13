import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const String _channelId = 'calorai_reminders';
  static const String _channelName = 'Meal & Water Reminders';
  static const String _channelDesc =
      'Daily reminders to log meals and drink water';

  static const int breakfastId = 1;
  static const int lunchId = 2;
  static const int dinnerId = 3;
  static const int waterBaseId = 10;
  static const List<int> waterHours = [8, 10, 12, 14, 16, 18, 20];

  static const String kBreakfast = 'notif_breakfast';
  static const String kLunch = 'notif_lunch';
  static const String kDinner = 'notif_dinner';
  static const String kWater = 'notif_water';

  static Future<void> init() async {
    tz.initializeTimeZones();
    try {
      final String localTz = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(localTz));
    } catch (_) {}

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );
  }

  /// Request notification permissions from the OS.
  /// iOS: shows the system dialog on the very first call; subsequent calls
  /// return the existing status without showing a dialog again.
  /// Android 13+: requests POST_NOTIFICATIONS permission.
  static Future<bool> requestPermissions() async {
    bool granted = false;

    // iOS / macOS
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      final iosGranted = await ios.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      granted = iosGranted ?? false;
    }

    // Android 13+ (API 33+) — no-op on older versions
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final androidGranted = await android.requestNotificationsPermission();
        granted = androidGranted ?? true;
      }
    } catch (_) {
      // requestNotificationsPermission may not exist on older flutter_local_notifications builds
    }

    return granted;
  }

  static Future<void> scheduleAllReminders() async {
    final prefs = await SharedPreferences.getInstance();

    final breakfast = prefs.getBool(kBreakfast) ?? true;
    final lunch = prefs.getBool(kLunch) ?? true;
    final dinner = prefs.getBool(kDinner) ?? true;
    final water = prefs.getBool(kWater) ?? true;

    if (breakfast) {
      await _scheduleDaily(
        id: breakfastId,
        title: '🍳 Breakfast Time',
        body: 'Time to log your breakfast and start the day right!',
        hour: 8,
        minute: 0,
      );
    } else {
      await _plugin.cancel(id: breakfastId);
    }

    if (lunch) {
      await _scheduleDaily(
        id: lunchId,
        title: '🥗 Lunch Time',
        body: "Don't forget to log your lunch!",
        hour: 13,
        minute: 0,
      );
    } else {
      await _plugin.cancel(id: lunchId);
    }

    if (dinner) {
      await _scheduleDaily(
        id: dinnerId,
        title: '🍽 Dinner Time',
        body: 'Log your dinner to stay on track with your goals.',
        hour: 19,
        minute: 0,
      );
    } else {
      await _plugin.cancel(id: dinnerId);
    }

    for (int i = 0; i < waterHours.length; i++) {
      final notifId = waterBaseId + i;
      if (water) {
        await _scheduleDaily(
          id: notifId,
          title: '💧 Hydration Reminder',
          body: 'Time to drink some water and stay hydrated!',
          hour: waterHours[i],
          minute: 0,
        );
      } else {
        await _plugin.cancel(id: notifId);
      }
    }
  }

  static Future<void> _scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    // Try exact alarm first; fall back to inexact if permission is denied
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: _nextDailyInstance(hour, minute),
        notificationDetails: NotificationDetails(
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: false,
            presentSound: true,
          ),
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDesc,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      // Exact alarms not permitted — use inexact (still fires, just not to the second)
      try {
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: _nextDailyInstance(hour, minute),
          notificationDetails: NotificationDetails(
            iOS: const DarwinNotificationDetails(
              presentAlert: true,
              presentBadge: false,
              presentSound: true,
            ),
            android: AndroidNotificationDetails(
              _channelId,
              _channelName,
              channelDescription: _channelDesc,
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexact,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } catch (_) {
        // Notifications not available — silently skip, never crash the app
      }
    }
  }

  static tz.TZDateTime _nextDailyInstance(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
