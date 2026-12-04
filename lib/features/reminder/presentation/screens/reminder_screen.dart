import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/smooth_modal.dart';
import '../../data/services/reminder_notification_service.dart';
import '../../data/services/reminder_storage.dart';
import 'reminder_settings_screen.dart';

class ReminderScreen extends StatefulWidget {
  final ReminderStorage storage;
  final ReminderNotificationService notificationService;

  const ReminderScreen({
    super.key,
    this.storage = const ReminderStorage(),
    this.notificationService = const ReminderNotificationService(),
  });

  @override
  State<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends State<ReminderScreen> {
  List<ReminderItem> _reminders = [];
  ReminderSettings _settings = const ReminderSettings();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final loadedReminders = await widget.storage.loadReminders();
    final loadedSettings = await widget.storage.loadSettings();
    if (!mounted) return;
    setState(() {
      _reminders = loadedReminders;
      _settings = loadedSettings;
      _isLoading = false;
    });
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReminderSettingsScreen(
          storage: widget.storage,
          notificationService: widget.notificationService,
        ),
      ),
    );
    await _loadData();
  }

  Future<void> _showAddReminderSheet() async {
    await SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) => _AddReminderSheet(
        settings: _settings,
        onSave: (newItem) async {
          setState(() {
            _reminders.add(newItem);
          });
          if (modalCtx.mounted) {
            Navigator.of(modalCtx).pop();
          }
          await widget.storage.saveReminders(_reminders);
          await widget.notificationService.scheduleReminder(newItem, _settings);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Pengingat "${newItem.title}" berhasil ditambahkan'),
                backgroundColor: AppColors.primaryDark,
              ),
            );
          }
        },
      ),
    );
  }

  Future<void> _togglePaid(int index) async {
    final updated = _reminders[index].copyWith(isPaid: !_reminders[index].isPaid);
    setState(() {
      _reminders[index] = updated;
    });
    await widget.storage.saveReminders(_reminders);
    if (updated.isPaid) {
      await widget.notificationService.cancelReminder(updated.id);
    } else {
      await widget.notificationService.scheduleReminder(updated, _settings);
    }
  }

  Future<void> _deleteReminder(int index) async {
    final removed = _reminders[index];
    setState(() {
      _reminders.removeAt(index);
    });
    await widget.storage.saveReminders(_reminders);
    await widget.notificationService.cancelReminder(removed.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Pengingat & Tagihan',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            key: const ValueKey('reminder_settings_button'),
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined, color: AppColors.textPrimary),
            tooltip: 'Atur Pengingat',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddReminderSheet,
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text(
          'Tambah Tagihan',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Daftar Tagihan & Pengingat',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_reminders.isEmpty)
              Container(
                key: const ValueKey('reminders_empty_state'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                ),
                child: Column(
                  children: [
                    Icon(Icons.alarm_off_rounded, size: 46, color: Colors.grey.shade300),
                    const SizedBox(height: 12),
                    const Text(
                      'Belum Ada Pengingat Tagihan',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ketuk + Tambah Tagihan untuk membuat pengingat harian, mingguan, atau bulanan.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: Colors.grey.shade500),
                    ),
                  ],
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _reminders.length,
                separatorBuilder: (context, index) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final item = _reminders[index];
                  return GestureDetector(
                    onTap: () => _togglePaid(index),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: item.isPaid
                              ? AppColors.border
                              : AppColors.primary.withValues(alpha: 0.3),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.02),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: item.isPaid
                                  ? AppColors.surfaceVariant
                                  : AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              Icons.notifications_active_rounded,
                              color: item.isPaid ? AppColors.textSecondary : AppColors.primaryDark,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    decoration: item.isPaid ? TextDecoration.lineThrough : null,
                                    color: item.isPaid
                                        ? AppColors.textSecondary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.scheduleSummary,
                                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (item.amount > 0) ...[
                                Text(
                                  CurrencyFormatter.format(item.amount),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: item.isPaid
                                        ? AppColors.textSecondary
                                        : AppColors.primaryDark,
                                  ),
                                ),
                                const SizedBox(height: 4),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: item.isPaid
                                      ? AppColors.successLight
                                      : AppColors.warningLight,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  item.isPaid ? 'Lunas' : 'Belum Bayar',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: item.isPaid ? AppColors.success : AppColors.warning,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: () => _deleteReminder(index),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: Colors.redAccent,
                            ),
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Hapus pengingat',
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}

class _AddReminderSheet extends StatefulWidget {
  final ReminderSettings settings;
  final Future<void> Function(ReminderItem item) onSave;

  const _AddReminderSheet({
    required this.settings,
    required this.onSave,
  });

  @override
  State<_AddReminderSheet> createState() => _AddReminderSheetState();
}

class _AddReminderSheetState extends State<_AddReminderSheet> {
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  ReminderFrequency _selectedFreq = ReminderFrequency.monthly;
  late DateTime _selectedDateTime;

  @override
  void initState() {
    super.initState();
    _selectedDateTime = widget.settings.defaultNextDateTimeFor(_selectedFreq);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh.$mm';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('add_reminder_bottom_sheet'),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Tambah Pengingat Tagihan',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('reminder_title_field'),
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'Nama Tagihan / Pengingat',
                hintText: 'Misal: Cicilan Motor, Listrik, Kos',
                filled: true,
                fillColor: AppColors.surfaceVariant,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('reminder_amount_field'),
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Perkiraan Nominal (Rp)',
                hintText: 'Opsional, misal 250000',
                filled: true,
                fillColor: AppColors.surfaceVariant,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ReminderFrequency>(
              key: const ValueKey('reminder_frequency_dropdown'),
              initialValue: _selectedFreq,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Tipe Pengingat',
                filled: true,
                fillColor: AppColors.surfaceVariant,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
              items: ReminderFrequency.values.map((freq) {
                return DropdownMenuItem<ReminderFrequency>(
                  value: freq,
                  child: Text(freq.label),
                );
              }).toList(),
              onChanged: (next) {
                if (next != null) {
                  setState(() {
                    _selectedFreq = next;
                    _selectedDateTime = widget.settings.defaultNextDateTimeFor(next);
                  });
                }
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    key: const ValueKey('reminder_date_picker_button'),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDateTime,
                        firstDate: DateTime.now().subtract(const Duration(days: 1)),
                        lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
                      );
                      if (picked != null && mounted) {
                        setState(() {
                          _selectedDateTime = DateTime(
                            picked.year,
                            picked.month,
                            picked.day,
                            _selectedDateTime.hour,
                            _selectedDateTime.minute,
                          );
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today_rounded,
                              size: 16, color: AppColors.primaryDark),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _formatDate(_selectedDateTime),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    key: const ValueKey('reminder_time_picker_button'),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
                      );
                      if (picked != null && mounted) {
                        setState(() {
                          _selectedDateTime = DateTime(
                            _selectedDateTime.year,
                            _selectedDateTime.month,
                            _selectedDateTime.day,
                            picked.hour,
                            picked.minute,
                          );
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.access_time_rounded,
                              size: 16, color: AppColors.primaryDark),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _formatTime(_selectedDateTime),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                key: const ValueKey('save_reminder_button'),
                onPressed: () async {
                  final title = _titleController.text.trim();
                  if (title.isEmpty) return;
                  final amount =
                      double.tryParse(_amountController.text.replaceAll(RegExp(r'[^0-9.]'), '')) ??
                          0.0;
                  final newItem = ReminderItem(
                    id: 'rem_${DateTime.now().microsecondsSinceEpoch}',
                    title: title,
                    amount: amount,
                    frequency: _selectedFreq,
                    scheduledAt: _selectedDateTime,
                  );
                  await widget.onSave(newItem);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text(
                  'Simpan Pengingat',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
