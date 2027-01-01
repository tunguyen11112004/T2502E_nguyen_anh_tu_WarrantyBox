import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/models/product.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String _channelId = 'warranty_reminders';
  static const String _channelName = 'Nhắc hạn bảo hành';
  static const String _channelDesc =
      'Thông báo nhắc trước khi thiết bị hết hạn bảo hành';

  Future<void> initialize() async {
    if (_initialized) return;

    tz.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));
    } catch (_) {
      // Fallback to UTC/default if timezone database lookup fails
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      await _plugin.initialize(settings: initSettings);
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _initialized = true;
    } catch (e) {
      debugPrint('NotificationService init skipped: $e');
    }
  }

  /// Schedules local reminders 30 days, 7 days, and 1 day before warranty expiry.
  Future<void> scheduleWarrantyReminders(Product product) async {
    if (!_initialized) await initialize();
    if (!_initialized) return;

    await cancelRemindersForProduct(product.id);

    final baseId = product.id.hashCode.abs() % 100000;
    final reminderOffsets = [30, 7, 1];
    final now = DateTime.now();

    for (var i = 0; i < reminderOffsets.length; i++) {
      final daysBefore = reminderOffsets[i];
      final triggerDate = DateTime(
        product.warrantyEndDate.year,
        product.warrantyEndDate.month,
        product.warrantyEndDate.day,
        9,
        0,
      ).subtract(Duration(days: daysBefore));

      if (triggerDate.isAfter(now)) {
        try {
          await _plugin.zonedSchedule(
            id: baseId + i,
            title: 'Sắp hết hạn bảo hành: ${product.name}',
            body:
                'Còn $daysBefore ngày hết hạn bảo hành tại ${product.seller.isEmpty ? 'cửa hàng' : product.seller}. Kiểm tra thiết bị ngay!',
            scheduledDate: tz.TZDateTime.from(triggerDate, tz.local),
            notificationDetails: const NotificationDetails(
              android: AndroidNotificationDetails(
                _channelId,
                _channelName,
                channelDescription: _channelDesc,
                importance: Importance.high,
                priority: Priority.high,
              ),
              iOS: DarwinNotificationDetails(),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        } catch (e) {
          debugPrint('Could not schedule notification: $e');
        }
      }
    }
  }

  Future<void> cancelRemindersForProduct(String productId) async {
    if (!_initialized) return;
    final baseId = productId.hashCode.abs() % 100000;
    for (var i = 0; i < 3; i++) {
      try {
        await _plugin.cancel(id: baseId + i);
      } catch (_) {}
    }
  }

  /// Sends an immediate test reminder notification so users can verify notifications on Emulator.
  Future<bool> showInstantReminder(Product product) async {
    if (!_initialized) await initialize();
    if (!_initialized) return false;

    try {
      await _plugin.show(
        id: DateTime.now().millisecondsSinceEpoch % 100000,
        title: 'Nhắc hạn bảo hành: ${product.name}',
        body:
            'Trạng thái: ${product.remainingLabel()}. Số seri: ${product.serialNumber.isEmpty ? 'Chưa cập nhật' : product.serialNumber}.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDesc,
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Instant notification failed: $e');
      return false;
    }
  }
}
