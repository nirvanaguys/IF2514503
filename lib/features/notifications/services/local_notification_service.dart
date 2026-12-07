import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/notification_models.dart';

/// Layanan notifikasi sistem (local notifications) untuk pengingat perawatan
/// tanaman dan notifikasi pembayaran agar muncul di status bar HP meskipun
/// aplikasi sedang ditutup.
class LocalNotificationService {
  static final LocalNotificationService _instance =
      LocalNotificationService._internal();

  factory LocalNotificationService() => _instance;

  LocalNotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const String _reminderChannelId = 'daunku_care_reminders';
  static const String _reminderChannelName = 'Pengingat Perawatan Tanaman';
  static const String _reminderChannelDesc =
      'Notifikasi jadwal penyiraman, pemupukan, dan perawatan tanaman DaunKu.';

  static const String _generalChannelId = 'daunku_general';
  static const String _generalChannelName = 'Notifikasi DaunKu';
  static const String _generalChannelDesc =
      'Notifikasi pembayaran, pesanan, dan informasi penting DaunKu.';

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;

    try {
      _configureLocalTimezone();

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings();
      const settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
      );

      await _plugin.initialize(settings: settings);

      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await androidPlugin?.requestNotificationsPermission();
      }

      _initialized = true;
    } catch (e) {
      debugPrint('LocalNotificationService.initialize skipped: $e');
    }
  }

  void _configureLocalTimezone() {
    tz_data.initializeTimeZones();
    final offset = DateTime.now().timeZoneOffset;

    String? preferredName;
    if (offset == const Duration(hours: 7)) {
      preferredName = 'Asia/Jakarta';
    } else if (offset == const Duration(hours: 8)) {
      preferredName = 'Asia/Makassar';
    } else if (offset == const Duration(hours: 9)) {
      preferredName = 'Asia/Jayapura';
    }

    if (preferredName != null) {
      try {
        tz.setLocalLocation(tz.getLocation(preferredName));
        return;
      } catch (_) {}
    }

    for (final entry in tz.timeZoneDatabase.locations.entries) {
      if (entry.value.currentTimeZone.offset == offset) {
        tz.setLocalLocation(entry.value);
        return;
      }
    }
  }

  int notificationIdForReminder(String reminderId) {
    final hash = reminderId.hashCode & 0x7FFFFFFF;
    return hash == 0 ? 1 : hash;
  }

  NotificationDetails _reminderNotificationDetails() {
    const androidDetails = AndroidNotificationDetails(
      _reminderChannelId,
      _reminderChannelName,
      channelDescription: _reminderChannelDesc,
      importance: Importance.max,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );
    const darwinDetails = DarwinNotificationDetails();
    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );
  }

  NotificationDetails _generalNotificationDetails() {
    const androidDetails = AndroidNotificationDetails(
      _generalChannelId,
      _generalChannelName,
      channelDescription: _generalChannelDesc,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );
    const darwinDetails = DarwinNotificationDetails();
    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );
  }

  Future<void> scheduleReminder(CareReminderModel reminder) async {
    if (kIsWeb) return;
    if (!_initialized) await initialize();
    if (!_initialized) return;

    final notifId = notificationIdForReminder(reminder.id);
    if (!reminder.isActive || reminder.isCompleted) {
      await cancelReminder(reminder.id);
      return;
    }

    final localTarget = reminder.scheduledAt.toLocal();
    if (!localTarget.isAfter(DateTime.now())) {
      return;
    }

    final tzScheduled = tz.TZDateTime.from(localTarget, tz.local);
    final title = 'Waktunya ${reminder.activityLabel}: ${reminder.title}';
    final body = reminder.notes != null && reminder.notes!.trim().isNotEmpty
        ? '${reminder.plantName} — ${reminder.notes!.trim()}'
        : 'Tanaman ${reminder.plantName} sudah waktunya dirawat.';

    DateTimeComponents? repeatComponent;
    if (reminder.repeatRule == 'daily') {
      repeatComponent = DateTimeComponents.time;
    } else if (reminder.repeatRule == 'weekly') {
      repeatComponent = DateTimeComponents.dayOfWeekAndTime;
    }

    try {
      await _plugin.zonedSchedule(
        id: notifId,
        title: title,
        body: body,
        scheduledDate: tzScheduled,
        notificationDetails: _reminderNotificationDetails(),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: repeatComponent,
        payload: 'reminder:${reminder.id}',
      );
    } catch (e) {
      try {
        await _plugin.zonedSchedule(
          id: notifId,
          title: title,
          body: body,
          scheduledDate: tzScheduled,
          notificationDetails: _reminderNotificationDetails(),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: repeatComponent,
          payload: 'reminder:${reminder.id}',
        );
      } catch (fallbackErr) {
        debugPrint('LocalNotificationService.scheduleReminder failed: $fallbackErr');
      }
    }
  }

  Future<void> cancelReminder(String reminderId) async {
    if (kIsWeb || !_initialized) return;
    try {
      await _plugin.cancel(id: notificationIdForReminder(reminderId));
    } catch (e) {
      debugPrint('LocalNotificationService.cancelReminder failed: $e');
    }
  }

  Future<void> syncReminders(List<CareReminderModel> reminders) async {
    if (kIsWeb) return;
    if (!_initialized) await initialize();
    if (!_initialized) return;

    for (final reminder in reminders) {
      if (reminder.isActive &&
          !reminder.isCompleted &&
          reminder.scheduledAt.toLocal().isAfter(DateTime.now())) {
        await scheduleReminder(reminder);
      } else {
        await cancelReminder(reminder.id);
      }
    }
  }

  Future<void> showInstantNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (kIsWeb) return;
    if (!_initialized) await initialize();
    if (!_initialized) return;

    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: _generalNotificationDetails(),
        payload: payload,
      );
    } catch (e) {
      debugPrint('LocalNotificationService.showInstantNotification failed: $e');
    }
  }
}
