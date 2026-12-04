import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ReminderType {
  scheduledBill,
  spendingLimit,
  lowBalance;

  String get label {
    switch (this) {
      case ReminderType.scheduledBill:
        return 'Jadwal & Tagihan';
      case ReminderType.spendingLimit:
        return 'Batas Pengeluaran';
      case ReminderType.lowBalance:
        return 'Saldo Menipis';
    }
  }

  static ReminderType fromKey(String? raw) {
    return ReminderType.values.firstWhere(
      (t) => t.name == raw,
      orElse: () => ReminderType.scheduledBill,
    );
  }
}

enum ReminderFrequency {
  daily,
  weekly,
  monthly;

  String get label {
    switch (this) {
      case ReminderFrequency.daily:
        return 'Pengingat harian';
      case ReminderFrequency.weekly:
        return 'Pengingat mingguan';
      case ReminderFrequency.monthly:
        return 'Pengingat bulanan';
    }
  }

  static ReminderFrequency fromKey(String? raw) {
    return ReminderFrequency.values.firstWhere(
      (f) => f.name == raw,
      orElse: () => ReminderFrequency.monthly,
    );
  }
}

class ReminderSoundOption {
  final String id; // notif_0 .. notif_4
  final String assetPath; // assets/sound/notif-0.mp3
  final String label;

  const ReminderSoundOption({
    required this.id,
    required this.assetPath,
    required this.label,
  });

  static const List<ReminderSoundOption> options = [
    ReminderSoundOption(
      id: 'notif_0',
      assetPath: 'sound/notif-0.mp3',
      label: 'Default (Notif 0)',
    ),
    ReminderSoundOption(
      id: 'notif_1',
      assetPath: 'sound/notif-1.mp3',
      label: 'Lembut (Notif 1)',
    ),
    ReminderSoundOption(
      id: 'notif_2',
      assetPath: 'sound/notif-2.mp3',
      label: 'Ceria (Notif 2)',
    ),
    ReminderSoundOption(
      id: 'notif_3',
      assetPath: 'sound/notif-3.mp3',
      label: 'Lonceng (Notif 3)',
    ),
    ReminderSoundOption(
      id: 'notif_4',
      assetPath: 'sound/notif-4.mp3',
      label: 'Tegas (Notif 4)',
    ),
  ];

  static ReminderSoundOption resolve(String? soundId) {
    return options.firstWhere(
      (o) => o.id == soundId,
      orElse: () => options.first,
    );
  }
}

class ReminderSettings {
  final int dailyHour;
  final int dailyMinute;
  final int weeklyWeekday; // 1 = Senin .. 7 = Minggu
  final int weeklyHour;
  final int weeklyMinute;
  final int monthlyDay; // 1..28
  final int monthlyHour;
  final int monthlyMinute;
  final bool notifyDayBefore; // H-1
  final bool notifyOnDueDay; // Hari H
  final String soundId; // notif_0 .. notif_4
  final bool autoOverspendingAlert;
  final int overspendingSpikePercent;
  final bool autoSavingsMilestone;

  const ReminderSettings({
    this.dailyHour = 20,
    this.dailyMinute = 0,
    this.weeklyWeekday = 1,
    this.weeklyHour = 9,
    this.weeklyMinute = 0,
    this.monthlyDay = 25,
    this.monthlyHour = 9,
    this.monthlyMinute = 0,
    this.notifyDayBefore = true,
    this.notifyOnDueDay = true,
    this.soundId = 'notif_0',
    this.autoOverspendingAlert = true,
    this.overspendingSpikePercent = 50,
    this.autoSavingsMilestone = true,
  });

  TimeOfDay defaultTimeFor(ReminderFrequency freq) {
    switch (freq) {
      case ReminderFrequency.daily:
        return TimeOfDay(hour: dailyHour, minute: dailyMinute);
      case ReminderFrequency.weekly:
        return TimeOfDay(hour: weeklyHour, minute: weeklyMinute);
      case ReminderFrequency.monthly:
        return TimeOfDay(hour: monthlyHour, minute: monthlyMinute);
    }
  }

  DateTime defaultNextDateTimeFor(ReminderFrequency freq, {DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    switch (freq) {
      case ReminderFrequency.daily:
        final candidate = DateTime(now.year, now.month, now.day, dailyHour, dailyMinute);
        return candidate.isAfter(now) ? candidate : candidate.add(const Duration(days: 1));
      case ReminderFrequency.weekly:
        final delta = (weeklyWeekday - now.weekday + 7) % 7;
        final targetDay = DateTime(now.year, now.month, now.day + delta, weeklyHour, weeklyMinute);
        return targetDay.isAfter(now) ? targetDay : targetDay.add(const Duration(days: 7));
      case ReminderFrequency.monthly:
        final clampedDay = monthlyDay.clamp(1, 28);
        final candidate = DateTime(now.year, now.month, clampedDay, monthlyHour, monthlyMinute);
        if (candidate.isAfter(now)) return candidate;
        return DateTime(now.year, now.month + 1, clampedDay, monthlyHour, monthlyMinute);
    }
  }

  ReminderSettings copyWith({
    int? dailyHour,
    int? dailyMinute,
    int? weeklyWeekday,
    int? weeklyHour,
    int? weeklyMinute,
    int? monthlyDay,
    int? monthlyHour,
    int? monthlyMinute,
    bool? notifyDayBefore,
    bool? notifyOnDueDay,
    String? soundId,
    bool? autoOverspendingAlert,
    int? overspendingSpikePercent,
    bool? autoSavingsMilestone,
  }) {
    return ReminderSettings(
      dailyHour: dailyHour ?? this.dailyHour,
      dailyMinute: dailyMinute ?? this.dailyMinute,
      weeklyWeekday: weeklyWeekday ?? this.weeklyWeekday,
      weeklyHour: weeklyHour ?? this.weeklyHour,
      weeklyMinute: weeklyMinute ?? this.weeklyMinute,
      monthlyDay: monthlyDay ?? this.monthlyDay,
      monthlyHour: monthlyHour ?? this.monthlyHour,
      monthlyMinute: monthlyMinute ?? this.monthlyMinute,
      notifyDayBefore: notifyDayBefore ?? this.notifyDayBefore,
      notifyOnDueDay: notifyOnDueDay ?? this.notifyOnDueDay,
      soundId: soundId ?? this.soundId,
      autoOverspendingAlert: autoOverspendingAlert ?? this.autoOverspendingAlert,
      overspendingSpikePercent: overspendingSpikePercent ?? this.overspendingSpikePercent,
      autoSavingsMilestone: autoSavingsMilestone ?? this.autoSavingsMilestone,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'dailyHour': dailyHour,
      'dailyMinute': dailyMinute,
      'weeklyWeekday': weeklyWeekday,
      'weeklyHour': weeklyHour,
      'weeklyMinute': weeklyMinute,
      'monthlyDay': monthlyDay,
      'monthlyHour': monthlyHour,
      'monthlyMinute': monthlyMinute,
      'notifyDayBefore': notifyDayBefore,
      'notifyOnDueDay': notifyOnDueDay,
      'soundId': soundId,
      'autoOverspendingAlert': autoOverspendingAlert,
      'overspendingSpikePercent': overspendingSpikePercent,
      'autoSavingsMilestone': autoSavingsMilestone,
    };
  }

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    return ReminderSettings(
      dailyHour: json['dailyHour'] is int ? json['dailyHour'] as int : 20,
      dailyMinute: json['dailyMinute'] is int ? json['dailyMinute'] as int : 0,
      weeklyWeekday: json['weeklyWeekday'] is int ? json['weeklyWeekday'] as int : 1,
      weeklyHour: json['weeklyHour'] is int ? json['weeklyHour'] as int : 9,
      weeklyMinute: json['weeklyMinute'] is int ? json['weeklyMinute'] as int : 0,
      monthlyDay: json['monthlyDay'] is int ? json['monthlyDay'] as int : 25,
      monthlyHour: json['monthlyHour'] is int ? json['monthlyHour'] as int : 9,
      monthlyMinute: json['monthlyMinute'] is int ? json['monthlyMinute'] as int : 0,
      notifyDayBefore: json['notifyDayBefore'] as bool? ?? true,
      notifyOnDueDay: json['notifyOnDueDay'] as bool? ?? true,
      soundId: (json['soundId'] as String?) ?? 'notif_0',
      autoOverspendingAlert: json['autoOverspendingAlert'] as bool? ?? true,
      overspendingSpikePercent:
          json['overspendingSpikePercent'] is int ? json['overspendingSpikePercent'] as int : 50,
      autoSavingsMilestone: json['autoSavingsMilestone'] as bool? ?? true,
    );
  }
}

class ReminderItem {
  final String id;
  final String title;
  final double amount;
  final ReminderFrequency frequency;
  final DateTime scheduledAt;
  final bool isPaid;
  final ReminderType type;
  final String? categoryId;
  final String? categoryName;
  final String? walletId;
  final String? walletName;
  final bool isEnabled;

  const ReminderItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.frequency,
    required this.scheduledAt,
    this.isPaid = false,
    this.type = ReminderType.scheduledBill,
    this.categoryId,
    this.categoryName,
    this.walletId,
    this.walletName,
    this.isEnabled = true,
  });

  String get scheduleSummary {
    if (type == ReminderType.spendingLimit) {
      final target = categoryName?.isNotEmpty == true ? categoryName! : 'Semua Kategori';
      return '${frequency.label} • $target';
    }
    if (type == ReminderType.lowBalance) {
      final target = walletName?.isNotEmpty == true ? walletName! : 'Semua Dompet Aktif';
      return 'Saldo minimum • $target';
    }
    final d = scheduledAt.day.toString().padLeft(2, '0');
    final m = scheduledAt.month.toString().padLeft(2, '0');
    final y = (scheduledAt.year % 100).toString().padLeft(2, '0');
    final hh = scheduledAt.hour.toString().padLeft(2, '0');
    final mm = scheduledAt.minute.toString().padLeft(2, '0');
    return '${frequency.label} • $d/$m/$y $hh.$mm';
  }

  ReminderItem copyWith({
    String? title,
    double? amount,
    ReminderFrequency? frequency,
    DateTime? scheduledAt,
    bool? isPaid,
    ReminderType? type,
    String? categoryId,
    String? categoryName,
    String? walletId,
    String? walletName,
    bool? isEnabled,
  }) {
    return ReminderItem(
      id: id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      frequency: frequency ?? this.frequency,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      isPaid: isPaid ?? this.isPaid,
      type: type ?? this.type,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      walletId: walletId ?? this.walletId,
      walletName: walletName ?? this.walletName,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'amount': amount,
      'frequency': frequency.name,
      'scheduledAt': scheduledAt.toIso8601String(),
      'isPaid': isPaid,
      'type': type.name,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'walletId': walletId,
      'walletName': walletName,
      'isEnabled': isEnabled,
    };
  }

  factory ReminderItem.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['amount'];
    return ReminderItem(
      id: (json['id'] as String?) ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: (json['title'] as String?) ?? '',
      amount: rawAmount is num ? rawAmount.toDouble() : 0.0,
      frequency: ReminderFrequency.fromKey(json['frequency'] as String?),
      scheduledAt: DateTime.tryParse((json['scheduledAt'] as String?) ?? '') ?? DateTime.now(),
      isPaid: json['isPaid'] as bool? ?? false,
      type: ReminderType.fromKey(json['type'] as String?),
      categoryId: json['categoryId'] as String?,
      categoryName: json['categoryName'] as String?,
      walletId: json['walletId'] as String?,
      walletName: json['walletName'] as String?,
      isEnabled: json['isEnabled'] as bool? ?? true,
    );
  }
}

class ReminderStorage {
  static const String _itemsKey = 'reminders_items_v2';
  static const String _settingsKey = 'reminders_settings_v1';
  static const String _alertHistoryKey = 'reminders_alert_history_v1';

  final SharedPreferences? _prefsOverride;

  const ReminderStorage({SharedPreferences? prefs}) : _prefsOverride = prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefsOverride ?? await SharedPreferences.getInstance();
  }

  Future<List<ReminderItem>> loadReminders() async {
    try {
      final prefs = await _getPrefs();
      final raw = prefs.getString(_itemsKey);
      if (raw == null || raw.trim().isEmpty) return [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ReminderItem.fromJson)
          .where((item) => item.title.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveReminders(List<ReminderItem> items) async {
    try {
      final prefs = await _getPrefs();
      await prefs.setString(_itemsKey, jsonEncode(items.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  Future<ReminderSettings> loadSettings() async {
    try {
      final prefs = await _getPrefs();
      final raw = prefs.getString(_settingsKey);
      if (raw == null || raw.trim().isEmpty) return const ReminderSettings();

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const ReminderSettings();
      return ReminderSettings.fromJson(decoded);
    } catch (_) {
      return const ReminderSettings();
    }
  }

  Future<void> saveSettings(ReminderSettings settings) async {
    try {
      final prefs = await _getPrefs();
      await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
    } catch (_) {}
  }

  Future<Set<String>> loadAlertHistory() async {
    try {
      final prefs = await _getPrefs();
      return (prefs.getStringList(_alertHistoryKey) ?? const []).toSet();
    } catch (_) {
      return {};
    }
  }

  Future<void> saveAlertHistory(Set<String> keys) async {
    try {
      final prefs = await _getPrefs();
      // Keep the most recent 200 keys so storage stays compact.
      final trimmed = keys.length > 200 ? keys.toList().sublist(keys.length - 200) : keys.toList();
      await prefs.setStringList(_alertHistoryKey, trimmed);
    } catch (_) {}
  }
}
