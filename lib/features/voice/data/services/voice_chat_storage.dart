import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/voice_chat_message.dart';

class VoiceChatStorage {
  static const MethodChannel _widgetChannel = MethodChannel('com.uangmu.uangmu/widget');
  static const String _messagesKey = 'voice_chat_messages_v1';
  static const String _shortcutsKey = 'voice_chat_shortcuts_v1';
  static const String _draftKey = 'voice_chat_draft_v1';
  static const int maxShortcuts = 6;

  static const List<String> defaultShortcuts = [
    'Cek kondisi keuanganku bulan ini',
    'Makan siang 25rb pakai SeaBank',
    'Pindahin 200rb dari BCA ke GoPay',
  ];

  final SharedPreferences? _prefsOverride;

  const VoiceChatStorage({SharedPreferences? prefs}) : _prefsOverride = prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefsOverride ?? await SharedPreferences.getInstance();
  }

  Future<List<VoiceChatMessage>> loadMessages() async {
    try {
      final prefs = await _getPrefs();
      if (_prefsOverride == null) {
        await prefs.reload();
      }
      final raw = prefs.getString(_messagesKey);
      if (raw == null || raw.trim().isEmpty) return [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];

      return decoded
          .whereType<Map<String, dynamic>>()
          .map(VoiceChatMessage.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMessages(List<VoiceChatMessage> messages) async {
    try {
      final prefs = await _getPrefs();
      final persistable = messages
          .where((m) => !m.isTyping)
          .map((m) => m.toJson())
          .toList();
      await prefs.setString(_messagesKey, jsonEncode(persistable));

      final lastText = messages
          .where((m) => !m.isTyping && m.text.trim().isNotEmpty)
          .lastOrNull
          ?.text
          .trim();
      if (lastText != null) {
        _widgetChannel
            .invokeMethod<void>('updateWidgetPreview', {'preview': lastText})
            .catchError((_) {});
      }
    } catch (_) {
      // Ignore storage failures so active chat interaction never crashes.
    }
  }

  Future<void> clearMessages() async {
    try {
      final prefs = await _getPrefs();
      await prefs.remove(_messagesKey);
    } catch (_) {}
  }

  Future<List<String>> loadShortcuts() async {
    try {
      final prefs = await _getPrefs();
      if (!prefs.containsKey(_shortcutsKey)) {
        return List<String>.from(defaultShortcuts);
      }
      final list = prefs.getStringList(_shortcutsKey) ?? const [];
      return list
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .take(maxShortcuts)
          .toList();
    } catch (_) {
      return List<String>.from(defaultShortcuts);
    }
  }

  Future<void> saveShortcuts(List<String> shortcuts) async {
    try {
      final prefs = await _getPrefs();
      final sanitized = shortcuts
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .take(maxShortcuts)
          .toList();
      await prefs.setStringList(_shortcutsKey, sanitized);
    } catch (_) {}
  }

  Future<String> loadDraft() async {
    try {
      final prefs = await _getPrefs();
      return prefs.getString(_draftKey) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> saveDraft(String draft) async {
    try {
      final prefs = await _getPrefs();
      if (draft.isEmpty) {
        await prefs.remove(_draftKey);
      } else {
        await prefs.setString(_draftKey, draft);
      }
    } catch (_) {}
  }

  Future<void> clearDraft() async {
    try {
      final prefs = await _getPrefs();
      await prefs.remove(_draftKey);
    } catch (_) {}
  }

  Future<void> appendBackgroundAiMessage({
    required VoiceChatMessage aiMessage,
    String? resolvedVoiceTranscript,
  }) async {
    final current = await loadMessages();
    final updated = List<VoiceChatMessage>.from(current)
      ..removeWhere((m) => m.isTyping);
    if (resolvedVoiceTranscript != null && resolvedVoiceTranscript.trim().isNotEmpty) {
      final lastVoiceIdx =
          updated.lastIndexWhere((m) => m.role == VoiceChatRole.user && m.isVoice);
      if (lastVoiceIdx != -1) {
        updated[lastVoiceIdx] = updated[lastVoiceIdx].copyWith(
          text: resolvedVoiceTranscript.trim(),
        );
      }
    }
    updated.add(aiMessage);
    await saveMessages(updated);
  }
}
