import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../database/database_helper.dart';

@immutable
class ExpiryReminderSettings {
  const ExpiryReminderSettings({
    this.enabled = true,
    this.threeDaysBefore = true,
    this.oneDayBefore = true,
    this.expiryDay = false,
    this.hour = 9,
    this.minute = 0,
  });

  final bool enabled;
  final bool threeDaysBefore;
  final bool oneDayBefore;
  final bool expiryDay;
  final int hour;
  final int minute;

  ExpiryReminderSettings copyWith({
    bool? enabled,
    bool? threeDaysBefore,
    bool? oneDayBefore,
    bool? expiryDay,
    int? hour,
    int? minute,
  }) {
    return ExpiryReminderSettings(
      enabled: enabled ?? this.enabled,
      threeDaysBefore: threeDaysBefore ?? this.threeDaysBefore,
      oneDayBefore: oneDayBefore ?? this.oneDayBefore,
      expiryDay: expiryDay ?? this.expiryDay,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
    );
  }

  List<int> get activeOffsets => [
    if (threeDaysBefore) 3,
    if (oneDayBefore) 1,
    if (expiryDay) 0,
  ];
}

@immutable
class ExpiryReminderEntry {
  const ExpiryReminderEntry({
    required this.batchId,
    required this.foodId,
    required this.foodName,
    required this.quantity,
    required this.unit,
    required this.expiryDate,
    required this.nextReminder,
  });

  final int batchId;
  final int foodId;
  final String foodName;
  final double quantity;
  final String unit;
  final DateTime expiryDate;
  final DateTime nextReminder;
}

@immutable
class ExpiringFoodEntry {
  const ExpiringFoodEntry({
    required this.batchId,
    required this.foodId,
    required this.foodName,
    required this.quantity,
    required this.unit,
    required this.expiryDate,
  });

  final int batchId;
  final int foodId;
  final String foodName;
  final double quantity;
  final String unit;
  final DateTime expiryDate;
}

class ExpiryNotificationService {
  ExpiryNotificationService._();

  static final instance = ExpiryNotificationService._();
  static const int _notificationIdNamespace = 0x60000000;
  static const int _notificationIdMask = 0x1fffffff;

  static const _enabledKey = 'expiry_reminder_enabled';
  static const _threeDaysKey = 'expiry_reminder_three_days';
  static const _oneDayKey = 'expiry_reminder_one_day';
  static const _expiryDayKey = 'expiry_reminder_expiry_day';
  static const _hourKey = 'expiry_reminder_hour';
  static const _minuteKey = 'expiry_reminder_minute';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    final timezone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timezone.identifier));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('notification_icon'),
    );
    await _plugin.initialize(settings: settings);
    _initialized = true;
    await reconcileSchedules();
  }

  static int notificationIdFor(int batchId, int offsetDays) {
    final offsetIndex = switch (offsetDays) {
      3 => 0,
      1 => 1,
      0 => 2,
      _ => throw ArgumentError.value(offsetDays, 'offsetDays'),
    };
    final value = (batchId * 3 + offsetIndex) & _notificationIdMask;
    return _notificationIdNamespace | value;
  }

  static DateTime? reminderDateTime({
    required String expiryDate,
    required int offsetDays,
    required int hour,
    required int minute,
    required DateTime now,
  }) {
    final expiry = DateTime.tryParse(expiryDate.trim().split('T').first);
    if (expiry == null) return null;
    final date = DateTime(
      expiry.year,
      expiry.month,
      expiry.day - offsetDays,
      hour,
      minute,
    );
    if (!date.isAfter(now)) return null;
    return date;
  }

  Future<ExpiryReminderSettings> loadSettings() async {
    final preferences = await SharedPreferences.getInstance();
    return ExpiryReminderSettings(
      enabled: preferences.getBool(_enabledKey) ?? true,
      threeDaysBefore: preferences.getBool(_threeDaysKey) ?? true,
      oneDayBefore: preferences.getBool(_oneDayKey) ?? true,
      expiryDay: preferences.getBool(_expiryDayKey) ?? false,
      hour: preferences.getInt(_hourKey) ?? 9,
      minute: preferences.getInt(_minuteKey) ?? 0,
    );
  }

  Future<bool> notificationsAllowed() async {
    try {
      final android = _androidPlugin;
      if (android == null) return false;
      return await android.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> exactAlarmsAllowed() async {
    try {
      final android = _androidPlugin;
      if (android == null) return false;
      return await android.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> saveSettings(ExpiryReminderSettings settings) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_enabledKey, settings.enabled);
    await preferences.setBool(_threeDaysKey, settings.threeDaysBefore);
    await preferences.setBool(_oneDayKey, settings.oneDayBefore);
    await preferences.setBool(_expiryDayKey, settings.expiryDay);
    await preferences.setInt(_hourKey, settings.hour);
    await preferences.setInt(_minuteKey, settings.minute);

    var permissionGranted = await notificationsAllowed();
    if (settings.enabled && !permissionGranted) {
      final android = _androidPlugin;
      permissionGranted =
          await android?.requestNotificationsPermission() ?? false;
    }

    if (settings.enabled && permissionGranted) {
      final android = _androidPlugin;
      final exactAllowed =
          await android?.canScheduleExactNotifications() ?? false;
      if (!exactAllowed) {
        // The OS may open its alarm-access settings. If it remains denied,
        // reconciliation uses an inexact schedule instead.
        await android?.requestExactAlarmsPermission();
      }
    }

    await reconcileSchedules();
    return permissionGranted && await notificationsAllowed();
  }

  Future<List<ExpiryReminderEntry>> loadScheduledEntries({
    DateTime? now,
  }) async {
    final settings = await loadSettings();
    if (!settings.enabled || settings.activeOffsets.isEmpty) return [];
    if (!await notificationsAllowed()) return [];

    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery('''
      SELECT b.id AS batch_id, f.id AS food_id, f.name AS food_name,
             b.quantity, b.unit, b.expiry_date
      FROM food_batches b
      INNER JOIN food_items f ON f.id = b.food_item_id
      WHERE b.is_archived = 0 AND f.is_archived = 0 AND b.quantity > 0
        AND b.expiry_date IS NOT NULL AND TRIM(b.expiry_date) != ''
      ORDER BY date(b.expiry_date) ASC, f.name COLLATE NOCASE ASC
    ''');
    final current = now ?? DateTime.now();
    final entries = <ExpiryReminderEntry>[];

    for (final row in rows) {
      final expiryText = row['expiry_date']?.toString() ?? '';
      final expiry = DateTime.tryParse(expiryText.split('T').first);
      if (expiry == null) continue;
      final futureReminders =
          settings.activeOffsets
              .map(
                (offset) => reminderDateTime(
                  expiryDate: expiryText,
                  offsetDays: offset,
                  hour: settings.hour,
                  minute: settings.minute,
                  now: current,
                ),
              )
              .whereType<DateTime>()
              .toList()
            ..sort();
      if (futureReminders.isEmpty) continue;

      entries.add(
        ExpiryReminderEntry(
          batchId: row['batch_id'] as int,
          foodId: row['food_id'] as int,
          foodName: row['food_name']?.toString() ?? 'Makanan',
          quantity: (row['quantity'] as num).toDouble(),
          unit: row['unit']?.toString() ?? 'pcs',
          expiryDate: expiry,
          nextReminder: futureReminders.first,
        ),
      );
    }
    return entries;
  }

  Future<List<ExpiringFoodEntry>> loadExpiringEntries() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery('''
      SELECT b.id AS batch_id, f.id AS food_id, f.name AS food_name,
             b.quantity, b.unit, b.expiry_date
      FROM food_batches b
      INNER JOIN food_items f ON f.id = b.food_item_id
      WHERE b.is_archived = 0 AND f.is_archived = 0 AND b.quantity > 0
        AND b.expiry_date IS NOT NULL AND TRIM(b.expiry_date) != ''
        AND date(b.expiry_date) >= date('now', 'localtime')
      ORDER BY date(b.expiry_date) ASC, f.name COLLATE NOCASE ASC
    ''');

    final entries = <ExpiringFoodEntry>[];
    for (final row in rows) {
      final expiryText = row['expiry_date']?.toString() ?? '';
      final expiry = DateTime.tryParse(expiryText.split('T').first);
      if (expiry == null) continue;

      entries.add(
        ExpiringFoodEntry(
          batchId: row['batch_id'] as int,
          foodId: row['food_id'] as int,
          foodName: row['food_name']?.toString() ?? 'Makanan',
          quantity: (row['quantity'] as num).toDouble(),
          unit: row['unit']?.toString() ?? 'pcs',
          expiryDate: expiry,
        ),
      );
    }
    return entries;
  }

  Future<void> reconcileSchedules() async {
    if (!_initialized) return;

    final settings = await loadSettings();
    final android = _androidPlugin;
    final allowed =
        android != null && (await android.areNotificationsEnabled() ?? false);
    final pending = await _plugin.pendingNotificationRequests();

    final rows =
        settings.enabled && allowed && settings.activeOffsets.isNotEmpty
        ? await (await DatabaseHelper.instance.database).rawQuery('''
            SELECT b.id AS batch_id, f.name AS food_name, b.expiry_date
            FROM food_batches b
            INNER JOIN food_items f ON f.id = b.food_item_id
            WHERE b.is_archived = 0 AND f.is_archived = 0 AND b.quantity > 0
              AND b.expiry_date IS NOT NULL AND TRIM(b.expiry_date) != ''
          ''')
        : <Map<String, Object?>>[];

    final current = tz.TZDateTime.now(tz.local);
    final desiredIds = <int>{};
    final schedules =
        <({int id, String name, int offset, tz.TZDateTime date})>[];

    for (final row in rows) {
      final batchId = row['batch_id'] as int;
      final expiryText = row['expiry_date']?.toString() ?? '';
      for (final offset in settings.activeOffsets) {
        final localDate = reminderDateTime(
          expiryDate: expiryText,
          offsetDays: offset,
          hour: settings.hour,
          minute: settings.minute,
          now: current,
        );
        if (localDate == null) continue;
        final id = notificationIdFor(batchId, offset);
        desiredIds.add(id);
        schedules.add((
          id: id,
          name: row['food_name']?.toString() ?? 'Makanan',
          offset: offset,
          date: tz.TZDateTime(
            tz.local,
            localDate.year,
            localDate.month,
            localDate.day,
            localDate.hour,
            localDate.minute,
          ),
        ));
      }
    }

    for (final request in pending) {
      if (_isExpiryNotificationId(request.id) &&
          !desiredIds.contains(request.id)) {
        await _plugin.cancel(id: request.id);
      }
    }

    final exactAllowed =
        android != null &&
        (await android.canScheduleExactNotifications() ?? false);
    for (final schedule in schedules) {
      final hari = switch (schedule.offset) {
        0 => 'hari ini',
        1 => '1 hari lagi',
        _ => '3 hari lagi',
      };
      await _plugin.zonedSchedule(
        id: schedule.id,
        title: 'Pengingat kedaluwarsa',
        body: '${schedule.name} kedaluwarsa $hari.',
        scheduledDate: schedule.date,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'foodwise_expiry_reminders',
            'Pengingat kedaluwarsa',
            channelDescription: 'Pengingat lokal tanggal kedaluwarsa batch.',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: exactAllowed
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'food_batch:${schedule.id}',
      );
    }
  }

  bool _isExpiryNotificationId(int id) =>
      id >= _notificationIdNamespace && id <= 0x7fffffff;

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
}
