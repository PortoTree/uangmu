import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../notification/data/services/app_notification_storage.dart';
import '../../../transaction/domain/models/transaction_model.dart';
import '../../../wallet/domain/models/wallet_model.dart';
import '../../../category/domain/models/category_model.dart';
import '../../domain/services/smart_reminder_evaluator.dart';
import 'reminder_storage.dart';

class ReminderNotificationService {
  static const MethodChannel _channel = MethodChannel('com.uangmu.uangmu/notifications');

  final ReminderStorage reminderStorage;
  final AppNotificationStorage notificationStorage;
  final SmartReminderEvaluator evaluator;

  const ReminderNotificationService({
    this.reminderStorage = const ReminderStorage(),
    this.notificationStorage = const AppNotificationStorage(),
    this.evaluator = const SmartReminderEvaluator(),
  });

  int _stableIntId(String key) {
    return key.hashCode & 0x7fffffff;
  }

  Future<void> initializeOnAppStart() async {
    try {
      await _channel.invokeMethod<bool>('ensureChannels');
    } catch (_) {}
    await requestPermission();
  }

  Future<void> requestPermission() async {
    try {
      await _channel.invokeMethod<bool>('requestPermission');
    } catch (_) {}
  }

  Future<void> playSoundPreview(String soundId) async {
    final sound = ReminderSoundOption.resolve(soundId);
    final player = AudioPlayer();
    try {
      await player.play(AssetSource(sound.assetPath));
    } catch (_) {}
  }

  Future<void> showTestNotification(ReminderSettings settings) async {
    await requestPermission();
    await playSoundPreview(settings.soundId);
    try {
      await _channel.invokeMethod('showImmediateNotification', {
        'id': 99001,
        'title': 'Tes Notifikasi Pengingat Temansly',
        'body': 'Suara ${ReminderSoundOption.resolve(settings.soundId).label} siap dipakai.',
        'soundId': settings.soundId,
      });
    } catch (_) {}
  }

  Future<void> scheduleReminder(ReminderItem item, ReminderSettings settings) async {
    if (item.type != ReminderType.scheduledBill) {
      return;
    }
    if (item.isPaid || !item.isEnabled) {
      await cancelReminder(item.id);
      return;
    }

    final now = DateTime.now();
    final amountText = item.amount > 0 ? ' (${CurrencyFormatter.format(item.amount)})' : '';

    // Record in-app notifications immediately before native OS alarm/permission calls
    if (settings.notifyOnDueDay) {
      await notificationStorage.upsertNotification(
        AppNotificationItem(
          id: '${item.id}_due',
          reminderId: item.id,
          title: 'Pengingat: ${item.title}$amountText',
          message: '${item.scheduleSummary} — ketuk Pengingat untuk menandai lunas.',
          createdAt: item.scheduledAt,
        ),
      );
    }
    if (settings.notifyDayBefore && item.frequency != ReminderFrequency.daily) {
      final dayBefore = item.scheduledAt.subtract(const Duration(days: 1));
      await notificationStorage.upsertNotification(
        AppNotificationItem(
          id: '${item.id}_h1',
          reminderId: item.id,
          title: 'H-1 Pengingat: ${item.title}$amountText',
          message: 'Akan jatuh tempo besok (${item.scheduleSummary}).',
          createdAt: dayBefore,
        ),
      );
    }

    await requestPermission();

    // Hari-H OS notification
    if (settings.notifyOnDueDay && item.scheduledAt.isAfter(now)) {
      final dueId = _stableIntId('${item.id}_due');
      try {
        await _channel.invokeMethod('scheduleReminder', {
          'id': dueId,
          'title': 'Pengingat Tagihan: ${item.title}',
          'body': 'Jadwal hari ini${amountText.isNotEmpty ? amountText : ''} (${item.frequency.label}).',
          'soundId': settings.soundId,
          'triggerAtMillis': item.scheduledAt.millisecondsSinceEpoch,
        });
      } catch (_) {}
    }

    // H-1 OS notification (applicable for weekly/monthly)
    if (settings.notifyDayBefore && item.frequency != ReminderFrequency.daily) {
      final dayBefore = item.scheduledAt.subtract(const Duration(days: 1));
      if (dayBefore.isAfter(now)) {
        final preId = _stableIntId('${item.id}_h1');
        try {
          await _channel.invokeMethod('scheduleReminder', {
            'id': preId,
            'title': 'Besok Jatuh Tempo: ${item.title}',
            'body': 'Jangan lupa siapkan dana$amountText untuk besok.',
            'soundId': settings.soundId,
            'triggerAtMillis': dayBefore.millisecondsSinceEpoch,
          });
        } catch (_) {}
      }
    }
  }

  Future<void> cancelReminder(String reminderId) async {
    try {
      await _channel.invokeMethod('cancelReminder', {'id': _stableIntId('${reminderId}_due')});
      await _channel.invokeMethod('cancelReminder', {'id': _stableIntId('${reminderId}_h1')});
    } catch (_) {}
    await notificationStorage.deleteByReminderId(reminderId);
  }

  Future<void> rescheduleAll() async {
    final reminders = await reminderStorage.loadReminders();
    final settings = await reminderStorage.loadSettings();
    for (final item in reminders) {
      if (item.type != ReminderType.scheduledBill) continue;
      if (item.isPaid || !item.isEnabled) {
        await cancelReminder(item.id);
      } else {
        await scheduleReminder(item, settings);
      }
    }
  }

  Future<SmartEvaluationResult> evaluateAndNotify({
    required List<WalletModel> wallets,
    required List<TransactionModel> transactions,
    List<CategoryRuleModel> categoryRules = const [],
    DateTime? referenceDate,
  }) async {
    final reminders = await reminderStorage.loadReminders();
    final settings = await reminderStorage.loadSettings();
    final triggeredKeys = await reminderStorage.loadAlertHistory();

    final result = evaluator.evaluate(
      reminders: reminders,
      settings: settings,
      wallets: wallets,
      transactions: transactions,
      triggeredKeys: triggeredKeys,
      categoryRules: categoryRules,
      referenceDate: referenceDate,
    );

    if (result.alerts.isNotEmpty) {
      await reminderStorage.saveAlertHistory(result.updatedTriggeredKeys);
      for (final alert in result.alerts) {
        await notificationStorage.upsertNotification(
          AppNotificationItem(
            id: alert.cooldownKey,
            reminderId: alert.reminderId,
            title: alert.title,
            message: alert.body,
            createdAt: alert.triggeredAt,
          ),
        );
        try {
          await _channel.invokeMethod('showImmediateNotification', {
            'id': _stableIntId(alert.cooldownKey),
            'title': alert.title,
            'body': alert.body,
            'soundId': settings.soundId,
          });
        } catch (_) {}
      }
    }

    return result;
  }
}
