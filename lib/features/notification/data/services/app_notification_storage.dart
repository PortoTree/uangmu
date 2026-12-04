import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppNotificationItem {
  final String id;
  final String reminderId;
  final String title;
  final String message;
  final DateTime createdAt;
  final bool isRead;

  const AppNotificationItem({
    required this.id,
    required this.reminderId,
    required this.title,
    required this.message,
    required this.createdAt,
    this.isRead = false,
  });

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      reminderId: reminderId,
      title: title,
      message: message,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'reminderId': reminderId,
      'title': title,
      'message': message,
      'createdAt': createdAt.toIso8601String(),
      'isRead': isRead,
    };
  }

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    return AppNotificationItem(
      id: (json['id'] as String?) ?? DateTime.now().microsecondsSinceEpoch.toString(),
      reminderId: (json['reminderId'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      message: (json['message'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ?? DateTime.now(),
      isRead: json['isRead'] as bool? ?? false,
    );
  }
}

class AppNotificationStorage {
  static const String _notificationsKey = 'app_notifications_v1';
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  final SharedPreferences? _prefsOverride;

  const AppNotificationStorage({SharedPreferences? prefs}) : _prefsOverride = prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefsOverride ?? await SharedPreferences.getInstance();
  }

  Future<List<AppNotificationItem>> loadNotifications() async {
    try {
      final prefs = await _getPrefs();
      final raw = prefs.getString(_notificationsKey);
      if (raw == null || raw.trim().isEmpty) return [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];

      final items = decoded
          .whereType<Map<String, dynamic>>()
          .map(AppNotificationItem.fromJson)
          .where((e) => e.title.isNotEmpty)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveNotifications(List<AppNotificationItem> items) async {
    try {
      final prefs = await _getPrefs();
      await prefs.setString(_notificationsKey, jsonEncode(items.map((e) => e.toJson()).toList()));
      revision.value++;
    } catch (_) {}
  }

  Future<void> upsertNotification(AppNotificationItem item) async {
    final current = await loadNotifications();
    final idx = current.indexWhere((e) => e.id == item.id);
    if (idx != -1) {
      current[idx] = item;
    } else {
      current.insert(0, item);
    }
    await saveNotifications(current);
  }

  Future<void> markAsRead(String id) async {
    final current = await loadNotifications();
    final updated = current
        .map((e) => e.id == id ? e.copyWith(isRead: true) : e)
        .toList();
    await saveNotifications(updated);
  }

  Future<void> deleteByReminderId(String reminderId) async {
    final current = await loadNotifications();
    final filtered = current.where((e) => e.reminderId != reminderId).toList();
    await saveNotifications(filtered);
  }

  Future<void> clearAll() async {
    await saveNotifications(const []);
  }
}
