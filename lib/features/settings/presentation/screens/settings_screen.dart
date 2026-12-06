import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../../reminder/presentation/screens/reminder_settings_screen.dart';
import '../../../voice/data/services/gemini_voice_service.dart';
import '../../../voice/domain/models/ai_persona.dart';
import '../../../voice/data/services/assistant_memory_storage.dart';

class SettingsScreen extends StatelessWidget {
  final SettingsRepository settingsRepository;
  final GeminiVoiceService? geminiVoiceService;

  const SettingsScreen({
    super.key,
    required this.settingsRepository,
    this.geminiVoiceService,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text(
          'Pengaturan',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.black87,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.shade200),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _SettingsMenuTile(
                  key: const ValueKey('settings_menu_assistant'),
                  icon: Icons.auto_awesome_rounded,
                  iconColor: const Color(0xFF10B981),
                  title: 'Pengaturan asisten',
                  subtitle: 'Gemini API Key, konfirmasi otomatis & persona AI',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AssistantSettingsScreen(
                          settingsRepository: settingsRepository,
                          geminiVoiceService: geminiVoiceService,
                        ),
                      ),
                    );
                  },
                ),
                Divider(height: 1, color: Colors.grey.shade200),
                _SettingsMenuTile(
                  key: const ValueKey('settings_menu_reminder'),
                  icon: Icons.alarm_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  title: 'Atur pengingat',
                  subtitle: 'Jadwal default harian/mingguan/bulanan, H-1 & suara',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ReminderSettingsScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsMenuTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SettingsMenuTile({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 22, color: iconColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}

class AssistantSettingsScreen extends StatefulWidget {
  final SettingsRepository settingsRepository;
  final GeminiVoiceService? geminiVoiceService;

  const AssistantSettingsScreen({
    super.key,
    required this.settingsRepository,
    this.geminiVoiceService,
  });

  @override
  State<AssistantSettingsScreen> createState() => _AssistantSettingsScreenState();
}

class _AssistantSettingsScreenState extends State<AssistantSettingsScreen> {
  final _keyController = TextEditingController();
  final _instructionController = TextEditingController();
  final AssistantMemoryStorage _memoryStorage = const AssistantMemoryStorage();
  bool _isByokEnabled = true;
  bool _autoConfirmEnabled = false;
  bool _isLoading = true;
  bool _isObscured = true;
  bool _hasSavedKey = false;
  AiPersona _selectedPersona = AiPersona.supportiveFriend;

  bool _isTesting = false;
  String? _testResult;
  bool _testSuccess = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _keyController.dispose();
    _instructionController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final apiKey = await widget.settingsRepository.getGeminiApiKey();
    final persona = await widget.settingsRepository.getAiPersona();
    final autoConfirm = await widget.settingsRepository.isAutoConfirmEnabled();
    final assistantInstruction =
        await widget.settingsRepository.getAssistantInstruction();

    if (mounted) {
      setState(() {
        _isByokEnabled = true;
        _autoConfirmEnabled = autoConfirm;
        _selectedPersona = persona;
        _instructionController.text = assistantInstruction;
        if (apiKey != null && apiKey.isNotEmpty) {
          _keyController.text = apiKey;
          _hasSavedKey = true;
        }
        _isLoading = false;
      });
    }
  }

  Future<void> _saveKey() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('API Key tidak boleh kosong')),
      );
      return;
    }

    final service = widget.geminiVoiceService ?? (context.mounted ? context.read<GeminiVoiceService>() : null);
    await widget.settingsRepository.saveGeminiApiKey(key);
    await widget.settingsRepository.setByokEnabled(_isByokEnabled);

    try {
      service?.clearModelCache();
    } catch (_) {}

    if (mounted) {
      setState(() => _hasSavedKey = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gemini API Key berhasil disimpan!'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    }
  }

  Future<void> _testConnection() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan API Key terlebih dahulu')),
      );
      return;
    }

    setState(() {
      _isTesting = true;
      _testResult = null;
    });

    try {
      final geminiService = widget.geminiVoiceService ?? context.read<GeminiVoiceService>();
      final model = await geminiService.testApiKey(key);
      if (mounted) {
        setState(() {
          _isTesting = false;
          _testSuccess = true;
          _testResult = 'Terhubung!\n'
          'Model aktif: $model';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isTesting = false;
          _testSuccess = false;
          _testResult = e.toString().replaceFirst('GeminiApiException: ', '');
        });
      }
    }
  }

  Future<void> _clearKey() async {
    final service = widget.geminiVoiceService ?? (context.mounted ? context.read<GeminiVoiceService>() : null);
    await widget.settingsRepository.clearGeminiApiKey();
    try {
      service?.clearModelCache();
    } catch (_) {}

    if (mounted) {
      setState(() {
        _keyController.clear();
        _hasSavedKey = false;
        _testResult = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gemini API Key telah dihapus')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text('Pengaturan Asisten'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.black87,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // BYOK Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.key_rounded,
                                color: theme.colorScheme.primary,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'BYOK Asisten AI',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Gunakan kunci API sendiri (Gratis)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              key: const ValueKey('settings_byok_status'),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'Aktif',
                                style: TextStyle(
                                  color: Color(0xFF047857),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.bolt_rounded,
                            color: Color(0xFF10B981),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ijinkan asisten konfirmasi otomatis?',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Colors.black87,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Jika aktif, aksi AI (transaksi, transfer, dompet, dll.) langsung diterapkan tanpa tombol konfirmasi manual. Berlaku di chat & widget.',
                                style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.35),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          key: const ValueKey('settings_auto_confirm_switch'),
                          value: _autoConfirmEnabled,
                          activeThumbColor: theme.colorScheme.primary,
                          onChanged: (val) {
                            setState(() => _autoConfirmEnabled = val);
                            widget.settingsRepository.setAutoConfirmEnabled(val);
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Temansly Asisten',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Aturan permanen agar asisten mengikuti konteks pribadimu.',
                          style: TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const ValueKey('settings_assistant_instruction'),
                          controller: _instructionController,
                          minLines: 4,
                          maxLines: 7,
                          onChanged: (value) {
                            widget.settingsRepository.setAssistantInstruction(value);
                          },
                          decoration: InputDecoration(
                            labelText: 'Temansly Asisten',
                            alignLabelWithHint: true,
                            hintText: 'Berikan petunjuk dan konteks tambahan kepada Temansly asisten (contoh: mulai sekarang namamu Pampam), asisten akan mengingatnya di obrolan',
                            filled: true,
                            fillColor: const Color(0xFFF3F4F6),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await _memoryStorage.clearMemory();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Memory asisten berhasil dihapus.')),
                            );
                          },
                          icon: const Icon(Icons.psychology_alt_rounded),
                          label: const Text('Hapus Memory Obrolan'),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Kepribadian Asisten AI Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0EA5E9).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.psychology_alt_rounded,
                                color: Color(0xFF0EA5E9),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Kepribadian Asisten AI',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    'Pilih gaya bicara & saran asisten keuanganmu',
                                    style: TextStyle(fontSize: 12, color: Colors.black54),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        for (final persona in AiPersona.values) ...[
                          InkWell(
                            key: ValueKey('settings_persona_${persona.name}'),
                            borderRadius: BorderRadius.circular(14),
                            onTap: () async {
                              setState(() => _selectedPersona = persona);
                              await widget.settingsRepository.setAiPersona(persona);
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: _selectedPersona == persona
                                    ? theme.colorScheme.primary.withValues(alpha: 0.08)
                                    : const Color(0xFFF9FAFB),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _selectedPersona == persona
                                      ? theme.colorScheme.primary
                                      : Colors.grey.shade200,
                                  width: _selectedPersona == persona ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _selectedPersona == persona
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_off_rounded,
                                    color: _selectedPersona == persona
                                        ? theme.colorScheme.primary
                                        : Colors.grey.shade400,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          persona.label,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.bold,
                                            color: _selectedPersona == persona
                                                ? theme.colorScheme.primary
                                                : Colors.black87,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          persona.shortDescription,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.black54,
                                            height: 1.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Gemini API Key',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        ...[
                          TextField(
                            key: const ValueKey('settings_api_key_field'),
                            controller: _keyController,
                            obscureText: _isObscured,
                            decoration: InputDecoration(
                              hintText: 'AIzaSy...',
                              filled: true,
                              fillColor: const Color(0xFFF3F4F6),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                              prefixIcon: const Icon(Icons.vpn_key_outlined, size: 20),
                              suffixIcon: IconButton(
                                icon: Icon(_isObscured ? Icons.visibility_off : Icons.visibility, size: 20),
                                onPressed: () => setState(() => _isObscured = !_isObscured),
                              ),
                            ),
                          ),
                          if (_testResult != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _testResult!,
                              style: TextStyle(
                                fontSize: 12,
                                color: _testSuccess ? const Color(0xFF047857) : Colors.red,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: _saveKey,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: theme.colorScheme.primary,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size.fromHeight(48),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                    textStyle: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  child: const Text(
                                    'Simpan Kunci',
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _isTesting ? null : _testConnection,
                                  icon: _isTesting
                                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                      : const Icon(Icons.network_check_rounded, size: 18),
                                  label: Text(_isTesting ? 'Cek...' : 'Tes AI'),
                                ),
                              ),
                              if (_hasSavedKey)
                                IconButton(
                                  onPressed: _clearKey,
                                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                                  tooltip: 'Hapus Kunci',
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  ...[
                    const SizedBox(height: 24),

                    // Info Cara Mendapatkan API Key
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.info_outline_rounded, color: Color(0xFF2563EB), size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Cara Mendapatkan Kunci Gemini Gratis:',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1E40AF),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8),
                          Text(
                            '1. Buka aistudio.google.com di browser laptop/HP kamu.\n'
                            '2. Login dengan akun Google kamu.\n'
                            '3. Klik tombol "Get API key" -> "Create API key".\n'
                            '4. Salin kunci dan tempelkan pada kolom di atas.\n'
                            '5. Klik "Tes AI" untuk memastikan koneksi aktif.',
                            style: TextStyle(fontSize: 12, color: Color(0xFF1E3A8A), height: 1.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
