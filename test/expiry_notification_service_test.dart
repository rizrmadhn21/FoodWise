import 'package:flutter_test/flutter_test.dart';
import 'package:foodwise/services/expiry_notification_service.dart';

void main() {
  group('ExpiryReminderSettings', () {
    test('default schedule follows the reminder settings design', () {
      const settings = ExpiryReminderSettings();

      expect(settings.enabled, isTrue);
      expect(settings.threeDaysBefore, isTrue);
      expect(settings.oneDayBefore, isTrue);
      expect(settings.expiryDay, isFalse);
      expect(settings.hour, 9);
      expect(settings.minute, 0);
      expect(settings.activeOffsets, [3, 1]);
    });

    test('enabling expiry-day reminders adds the day-H offset', () {
      const settings = ExpiryReminderSettings(expiryDay: true);

      expect(settings.activeOffsets, [3, 1, 0]);
    });
  });

  group('reminderDateTime', () {
    final now = DateTime(2026, 11, 1, 8);

    test('creates the selected local reminder time before expiry', () {
      final reminder = ExpiryNotificationService.reminderDateTime(
        expiryDate: '2026-11-04',
        offsetDays: 3,
        hour: 9,
        minute: 0,
        now: now,
      );

      expect(reminder, DateTime(2026, 11, 1, 9));
    });

    test('does not schedule a reminder whose time has passed', () {
      final reminder = ExpiryNotificationService.reminderDateTime(
        expiryDate: '2026-11-04',
        offsetDays: 3,
        hour: 9,
        minute: 0,
        now: DateTime(2026, 11, 1, 9),
      );

      expect(reminder, isNull);
    });

    test('does not schedule an invalid or missing expiry date', () {
      expect(
        ExpiryNotificationService.reminderDateTime(
          expiryDate: '',
          offsetDays: 1,
          hour: 9,
          minute: 0,
          now: now,
        ),
        isNull,
      );
    });
  });

  test('notification identifiers remain stable and distinct per offset', () {
    final threeDays = ExpiryNotificationService.notificationIdFor(25, 3);
    final oneDay = ExpiryNotificationService.notificationIdFor(25, 1);
    final expiryDay = ExpiryNotificationService.notificationIdFor(25, 0);

    expect(threeDays, ExpiryNotificationService.notificationIdFor(25, 3));
    expect({threeDays, oneDay, expiryDay}, hasLength(3));
  });
}
