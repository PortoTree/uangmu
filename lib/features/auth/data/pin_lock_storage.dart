import 'package:shared_preferences/shared_preferences.dart';

class PinLockStorage {
  static const _pinKey = 'uangmu_app_pin';
  static const _questionKey = 'uangmu_pin_question';
  static const _answerKey = 'uangmu_pin_answer';

  final SharedPreferences? _prefsOverride;

  const PinLockStorage({SharedPreferences? prefs}) : _prefsOverride = prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefsOverride ?? await SharedPreferences.getInstance();
  }

  Future<bool> hasPin() async {
    final prefs = await _getPrefs();
    final pin = prefs.getString(_pinKey);
    return pin != null && pin.length == 6;
  }

  Future<bool> verifyPin(String pin) async {
    final prefs = await _getPrefs();
    final saved = prefs.getString(_pinKey);
    return saved != null && saved == pin;
  }

  Future<void> savePin(
    String pin, {
    String? question,
    String? answer,
  }) async {
    final prefs = await _getPrefs();
    await prefs.setString(_pinKey, pin);
    if (question != null &&
        question.trim().isNotEmpty &&
        answer != null &&
        answer.trim().isNotEmpty) {
      await prefs.setString(_questionKey, question.trim());
      await prefs.setString(_answerKey, answer.trim().toLowerCase());
    }
  }

  Future<String?> getSecurityQuestion() async {
    final prefs = await _getPrefs();
    final q = prefs.getString(_questionKey);
    return (q != null && q.trim().isNotEmpty) ? q.trim() : null;
  }

  Future<bool> verifySecurityAnswer(String answer) async {
    final prefs = await _getPrefs();
    final saved = prefs.getString(_answerKey);
    if (saved == null || saved.isEmpty) return false;
    return saved == answer.trim().toLowerCase();
  }

  Future<void> clearPin() async {
    final prefs = await _getPrefs();
    await prefs.remove(_pinKey);
    await prefs.remove(_questionKey);
    await prefs.remove(_answerKey);
  }
}
