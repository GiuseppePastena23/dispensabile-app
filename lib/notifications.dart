import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class AppNotifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    // Il fuso orario del telefono non viene letto da solo: uso l'ora italiana.
    try {
      tz.setLocalLocation(tz.getLocation('Europe/Rome'));
    } catch (_) {}
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await _plugin.initialize(settings);
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
    _ready = true;
  }

  static Future<void> show(String title, String body) async {
    await init();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'spesa', 'Spesa',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
    await _plugin.show(0, title, body, details);
  }

  static Future<void> scheduleDaily(int id, String title, String body, int hour, int minute) async {
    await init();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'spesa_daily', 'Spesa promemoria',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    await _plugin.zonedSchedule(
      id, title, body, scheduled, details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static const defaultSummaryHour = 8;
  static const defaultSummaryMinute = 0;
  static const defaultWaterHour = 15;
  static const defaultWaterMinute = 0;

  /// Programma i due promemoria giornalieri alle ore scelte.
  static Future<void> scheduleReminders({
    required int summaryHour,
    required int summaryMinute,
    required int waterHour,
    required int waterMinute,
  }) async {
    await scheduleDaily(1, 'Spesa', 'Controlla scorte e scadenze.', summaryHour, summaryMinute);
    await scheduleDaily(2, 'Acqua', 'Ricordati di bere.', waterHour, waterMinute);
  }

  static Future<void> cancel(int id) async {
    await init();
    await _plugin.cancel(id);
  }
}
