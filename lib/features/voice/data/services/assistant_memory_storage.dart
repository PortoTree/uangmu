import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AssistantMemoryStorage {
  final FlutterSecureStorage _storage;

  static const _memoryKey = 'temansly_assistant_memory_v1';
  static const int maxEntries = 60;

  const AssistantMemoryStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  AssistantMemoryStorage.withStorage(this._storage);

  Future<List<String>> loadMemory() async {
    final raw = await _storage.read(key: _memoryKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded.whereType<String>().take(maxEntries).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> rememberTurn({required String userText, required String assistantText}) async {
    final user = userText.trim();
    final assistant = assistantText.trim();
    if (user.isEmpty && assistant.isEmpty) return;

    final entries = await loadMemory();
    if (user.isNotEmpty) entries.add('User: $user');
    if (assistant.isNotEmpty) entries.add('Asisten: $assistant');

    if (entries.length > maxEntries) {
      entries.removeRange(0, entries.length - maxEntries);
    }
    await _storage.write(key: _memoryKey, value: jsonEncode(entries));
  }

  Future<void> rememberFact(String fact) async {
    final clean = fact.trim();
    if (clean.isEmpty) return;
    final entries = await loadMemory();
    if (!entries.contains('Fakta: $clean')) {
      entries.add('Fakta: $clean');
    }
    if (entries.length > maxEntries) {
      entries.removeRange(0, entries.length - maxEntries);
    }
    await _storage.write(key: _memoryKey, value: jsonEncode(entries));
  }

  Future<void> clearMemory() async {
    await _storage.delete(key: _memoryKey);
  }
}
