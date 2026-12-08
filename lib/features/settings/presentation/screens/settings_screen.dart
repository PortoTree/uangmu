import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../backup/data/financial_backup_service.dart';
import '../../../backup/presentation/financial_backup_screen.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../../reminder/presentation/screens/reminder_settings_screen.dart';
import '../../../voice/domain/models/ai_persona.dart';
import '../../../voice/data/services/assistant_memory_storage.dart';

class SettingsScreen extends StatelessWidget {
  final SettingsRepository settingsRepository;
  final FinancialBackupService? backupService;

  const SettingsScreen({
    super.key,
    required this.settingsRepository,
    this.backupService,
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
                  key: const ValueKey('settings_menu_backup'),
                  icon: Icons.backup_rounded,
                  iconColor: const Color(0xFF0F766E),
                  title: 'Backup data',
                  subtitle: 'Ekspor atau pulihkan file backup terenkripsi',
                  onTap: () {
                    final service =
                        backupService ??
                        _readOptionalRepository<FinancialBackupService>(
                          context,
                        );
                    if (service == null) return;
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            FinancialBackupScreen(backupService: service),
                      ),
                    );
                  },
                ),
                Divider(height: 1, color: Colors.grey.shade200),
                _SettingsMenuTile(
                  key: const ValueKey('settings_menu_assistant'),
                  icon: Icons.auto_awesome_rounded,
                  iconColor: const Color(0xFF10B981),
                  title: 'Pengaturan asisten',
                  subtitle: 'Konfirmasi otomatis, instruksi & persona AI',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AssistantSettingsScreen(
                          settingsRepository: settingsRepository,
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
                  subtitle:
                      'Jadwal default harian/mingguan/bulanan, H-1 & suara',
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

T? _readOptionalRepository<T>(BuildContext context) {
  try {
    return context.read<T>();
  } catch (_) {
    return null;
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
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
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

  const AssistantSettingsScreen({super.key, required this.settingsRepository});

  @override
  State<AssistantSettingsScreen> createState() =>
      _AssistantSettingsScreenState();
}

class _AssistantSettingsScreenState extends State<AssistantSettingsScreen> {
  final _instructionController = TextEditingController();
  final AssistantMemoryStorage _memoryStorage = const AssistantMemoryStorage();
  bool _autoConfirmEnabled = false;
  bool _isLoading = true;
  AiPersona _selectedPersona = AiPersona.supportiveFriend;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _instructionController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final persona = await widget.settingsRepository.getAiPersona();
    final autoConfirm = await widget.settingsRepository.isAutoConfirmEnabled();
    final assistantInstruction = await widget.settingsRepository
        .getAssistantInstruction();

    if (mounted) {
      setState(() {
        _autoConfirmEnabled = autoConfirm;
        _selectedPersona = persona;
        _instructionController.text = assistantInstruction;
        _isLoading = false;
      });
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
                            color: const Color(
                              0xFF10B981,
                            ).withValues(alpha: 0.1),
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
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                  height: 1.35,
                                ),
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
                            widget.settingsRepository.setAutoConfirmEnabled(
                              val,
                            );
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
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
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
                            widget.settingsRepository.setAssistantInstruction(
                              value,
                            );
                          },
                          decoration: InputDecoration(
                            labelText: 'Temansly Asisten',
                            alignLabelWithHint: true,
                            hintText:
                                'Berikan petunjuk dan konteks tambahan kepada Temansly asisten (contoh: mulai sekarang namamu Pampam), asisten akan mengingatnya di obrolan',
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
                              const SnackBar(
                                content: Text(
                                  'Memory asisten berhasil dihapus.',
                                ),
                              ),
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
                                color: const Color(
                                  0xFF0EA5E9,
                                ).withValues(alpha: 0.1),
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
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    'Pilih gaya bicara & saran asisten keuanganmu',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.black54,
                                    ),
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
                              await widget.settingsRepository.setAiPersona(
                                persona,
                              );
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: _selectedPersona == persona
                                    ? theme.colorScheme.primary.withValues(
                                        alpha: 0.08,
                                      )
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                ],
              ),
            ),
    );
  }
}
