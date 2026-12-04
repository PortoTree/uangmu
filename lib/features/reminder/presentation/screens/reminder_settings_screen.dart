import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/services/reminder_notification_service.dart';
import '../../data/services/reminder_storage.dart';

class ReminderSettingsScreen extends StatefulWidget {
  final ReminderStorage storage;
  final ReminderNotificationService notificationService;

  const ReminderSettingsScreen({
    super.key,
    this.storage = const ReminderStorage(),
    this.notificationService = const ReminderNotificationService(),
  });

  @override
  State<ReminderSettingsScreen> createState() => _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState extends State<ReminderSettingsScreen> {
  ReminderSettings _settings = const ReminderSettings();
  bool _isLoading = true;

  static const List<String> _weekdayNames = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loaded = await widget.storage.loadSettings();
    if (!mounted) return;
    setState(() {
      _settings = loaded;
      _isLoading = false;
    });
  }

  Future<void> _updateSettings(ReminderSettings next) async {
    setState(() => _settings = next);
    await widget.storage.saveSettings(next);
    await widget.notificationService.rescheduleAll();
  }

  String _fmtTime(int hour, int minute) {
    return '${hour.toString().padLeft(2, '0')}.${minute.toString().padLeft(2, '0')}';
  }

  Future<void> _pickTime({
    required int initialHour,
    required int initialMinute,
    required ValueChanged<TimeOfDay> onSelected,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHour, minute: initialMinute),
    );
    if (picked != null && mounted) {
      onSelected(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Atur Pengingat',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 19,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Jadwal Default Pengingat',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildCard(
                    child: Column(
                      children: [
                        _buildScheduleTile(
                          icon: Icons.today_rounded,
                          color: AppColors.primary,
                          title: 'Pengingat harian',
                          subtitle: 'Setiap hari pukul ${_fmtTime(_settings.dailyHour, _settings.dailyMinute)}',
                          onTap: () => _pickTime(
                            initialHour: _settings.dailyHour,
                            initialMinute: _settings.dailyMinute,
                            onSelected: (t) => _updateSettings(
                              _settings.copyWith(dailyHour: t.hour, dailyMinute: t.minute),
                            ),
                          ),
                        ),
                        Divider(height: 1, color: Colors.grey.shade200),
                        _buildScheduleTile(
                          icon: Icons.view_week_rounded,
                          color: const Color(0xFF8B5CF6),
                          title: 'Pengingat mingguan',
                          subtitle:
                              'Setiap ${_weekdayNames[(_settings.weeklyWeekday - 1).clamp(0, 6)]} • ${_fmtTime(_settings.weeklyHour, _settings.weeklyMinute)}',
                          trailing: DropdownButton<int>(
                            value: _settings.weeklyWeekday,
                            underline: const SizedBox.shrink(),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                            items: List.generate(7, (idx) {
                              return DropdownMenuItem<int>(
                                value: idx + 1,
                                child: Text(_weekdayNames[idx]),
                              );
                            }),
                            onChanged: (val) {
                              if (val != null) {
                                _updateSettings(_settings.copyWith(weeklyWeekday: val));
                              }
                            },
                          ),
                          onTap: () => _pickTime(
                            initialHour: _settings.weeklyHour,
                            initialMinute: _settings.weeklyMinute,
                            onSelected: (t) => _updateSettings(
                              _settings.copyWith(weeklyHour: t.hour, weeklyMinute: t.minute),
                            ),
                          ),
                        ),
                        Divider(height: 1, color: Colors.grey.shade200),
                        _buildScheduleTile(
                          icon: Icons.calendar_month_rounded,
                          color: const Color(0xFF10B981),
                          title: 'Pengingat bulanan',
                          subtitle:
                              'Setiap tanggal ${_settings.monthlyDay} • ${_fmtTime(_settings.monthlyHour, _settings.monthlyMinute)}',
                          trailing: DropdownButton<int>(
                            value: _settings.monthlyDay.clamp(1, 28),
                            underline: const SizedBox.shrink(),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                            items: List.generate(28, (idx) {
                              final day = idx + 1;
                              return DropdownMenuItem<int>(
                                value: day,
                                child: Text('Tgl $day'),
                              );
                            }),
                            onChanged: (val) {
                              if (val != null) {
                                _updateSettings(_settings.copyWith(monthlyDay: val));
                              }
                            },
                          ),
                          onTap: () => _pickTime(
                            initialHour: _settings.monthlyHour,
                            initialMinute: _settings.monthlyMinute,
                            onSelected: (t) => _updateSettings(
                              _settings.copyWith(monthlyHour: t.hour, monthlyMinute: t.minute),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),
                  const Text(
                    'Waktu Notifikasi',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildCard(
                    child: Column(
                      children: [
                        SwitchListTile.adaptive(
                          key: const ValueKey('reminder_h1_switch'),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          title: const Text(
                            'Pengingat H-1',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          subtitle: const Text(
                            'Kirim notifikasi 1 hari sebelum jadwal mingguan/bulanan',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          activeTrackColor: AppColors.primary,
                          value: _settings.notifyDayBefore,
                          onChanged: (val) =>
                              _updateSettings(_settings.copyWith(notifyDayBefore: val)),
                        ),
                        Divider(height: 1, color: Colors.grey.shade200),
                        SwitchListTile.adaptive(
                          key: const ValueKey('reminder_hari_h_switch'),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          title: const Text(
                            'Pengingat Hari-H',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          subtitle: const Text(
                            'Kirim notifikasi tepat pada tanggal dan jam pengingat',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          activeTrackColor: AppColors.primary,
                          value: _settings.notifyOnDueDay,
                          onChanged: (val) =>
                              _updateSettings(_settings.copyWith(notifyOnDueDay: val)),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),
                  const Text(
                    'Pemantau Pintar Otomatis',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildCard(
                    child: Column(
                      children: [
                        SwitchListTile.adaptive(
                          key: const ValueKey('reminder_overspending_switch'),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          title: const Text(
                            'Deteksi Boros Otomatis',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          subtitle: Text(
                            'Ingatkan saat pengeluaran harian melonjak >${_settings.overspendingSpikePercent}% di atas rata-rata',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          activeTrackColor: AppColors.primary,
                          value: _settings.autoOverspendingAlert,
                          onChanged: (val) =>
                              _updateSettings(_settings.copyWith(autoOverspendingAlert: val)),
                        ),
                        if (_settings.autoOverspendingAlert) ...[
                          Divider(height: 1, color: Colors.grey.shade200),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            child: Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Ambang Lonjakan Boros',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                DropdownButton<int>(
                                  value: const [30, 50, 100].contains(_settings.overspendingSpikePercent)
                                      ? _settings.overspendingSpikePercent
                                      : 50,
                                  underline: const SizedBox.shrink(),
                                  items: const [
                                    DropdownMenuItem(value: 30, child: Text('+30%')),
                                    DropdownMenuItem(value: 50, child: Text('+50%')),
                                    DropdownMenuItem(value: 100, child: Text('+100%')),
                                  ],
                                  onChanged: (val) {
                                    if (val != null) {
                                      _updateSettings(
                                        _settings.copyWith(overspendingSpikePercent: val),
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                        Divider(height: 1, color: Colors.grey.shade200),
                        SwitchListTile.adaptive(
                          key: const ValueKey('reminder_savings_milestone_switch'),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          title: const Text(
                            'Milestone Target Tabungan',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          subtitle: const Text(
                            'Kirim notifikasi saat dompet tabungan capai 50%, 80%, & 100%',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          activeTrackColor: AppColors.primary,
                          value: _settings.autoSavingsMilestone,
                          onChanged: (val) =>
                              _updateSettings(_settings.copyWith(autoSavingsMilestone: val)),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),
                  const Text(
                    'Suara Notifikasi',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildCard(
                    child: Column(
                      children: ReminderSoundOption.options.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final sound = entry.value;
                        final isSelected = _settings.soundId == sound.id;
                        return Column(
                          children: [
                            if (idx > 0) Divider(height: 1, color: Colors.grey.shade200),
                            InkWell(
                              key: ValueKey('sound_option_${sound.id}'),
                              onTap: () {
                                _updateSettings(_settings.copyWith(soundId: sound.id));
                                widget.notificationService.playSoundPreview(sound.id);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                child: Row(
                                  children: [
                                    Icon(
                                      isSelected
                                          ? Icons.radio_button_checked_rounded
                                          : Icons.radio_button_unchecked_rounded,
                                      size: 20,
                                      color: isSelected ? AppColors.primary : Colors.grey,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        sound.label,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight:
                                              isSelected ? FontWeight.bold : FontWeight.w500,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          widget.notificationService.playSoundPreview(sound.id),
                                      icon: const Icon(
                                        Icons.volume_up_rounded,
                                        size: 20,
                                        color: AppColors.primary,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Putar suara',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),

                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => widget.notificationService.showTestNotification(_settings),
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Tes Notifikasi & Suara'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryDark,
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _buildScheduleTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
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
            if (trailing != null) ...[
              const SizedBox(width: 6),
              trailing,
            ] else
              const Icon(Icons.access_time_rounded, size: 18, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}
