import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/smooth_modal.dart';
import '../../../category/domain/models/category_model.dart';
import '../../../category/domain/repositories/category_repository.dart';
import '../../../transaction/domain/models/transaction_model.dart';
import '../../../transaction/presentation/bloc/transaction_bloc.dart';
import '../../../wallet/domain/models/wallet_model.dart';
import '../../../wallet/presentation/bloc/wallet_bloc.dart';
import '../../data/services/reminder_notification_service.dart';
import '../../data/services/reminder_storage.dart';
import '../../domain/services/smart_reminder_evaluator.dart';
import 'reminder_settings_screen.dart';

enum _ReminderFilter { all, scheduled, limits, savingsAndBalance }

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
  List<CategoryModel> _expenseCategories = [];
  List<CategoryRuleModel> _categoryRules = [];
  List<WalletModel> _wallets = [];
  List<TransactionModel> _transactions = [];
  SmartEvaluationResult _evalResult = const SmartEvaluationResult();
  _ReminderFilter _activeFilter = _ReminderFilter.all;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final loadedReminders = await widget.storage.loadReminders();
    final loadedSettings = await widget.storage.loadSettings();
    final triggeredKeys = await widget.storage.loadAlertHistory();

    List<WalletModel> wallets = [];
    List<TransactionModel> transactions = [];
    List<CategoryModel> categories = [];
    List<CategoryRuleModel> categoryRules = [];

    if (mounted) {
      try {
        wallets = context.read<WalletBloc>().state.wallets;
      } catch (_) {}
      try {
        transactions = context.read<TransactionBloc>().state.transactions;
      } catch (_) {}
      try {
        categories = await context.read<CategoryRepository>().getCategories('expense');
        categoryRules = await context.read<CategoryRepository>().getAllCategoryRules();
      } catch (_) {}
    }

    final eval = widget.notificationService.evaluator.evaluate(
      reminders: loadedReminders,
      settings: loadedSettings,
      wallets: wallets,
      transactions: transactions,
      triggeredKeys: triggeredKeys,
      categoryRules: categoryRules,
    );

    if (!mounted) return;
    setState(() {
      _reminders = loadedReminders;
      _settings = loadedSettings;
      _wallets = wallets;
      _transactions = transactions;
      _expenseCategories = categories;
      _categoryRules = categoryRules;
      _evalResult = eval;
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
        expenseCategories: _expenseCategories,
        wallets: _wallets.where((w) => w.isActive).toList(),
        onSave: (newItem) async {
          setState(() {
            _reminders.add(newItem);
          });
          if (modalCtx.mounted) {
            Navigator.of(modalCtx).pop();
          }
          await widget.storage.saveReminders(_reminders);
          if (newItem.type == ReminderType.scheduledBill) {
            await widget.notificationService.scheduleReminder(newItem, _settings);
          } else {
            await widget.notificationService.evaluateAndNotify(
              wallets: _wallets,
              transactions: _transactions,
              categoryRules: _categoryRules,
            );
          }
          await _loadData();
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
    final item = _reminders[index];
    final updated = item.type == ReminderType.scheduledBill
        ? item.copyWith(isPaid: !item.isPaid)
        : item.copyWith(isEnabled: !item.isEnabled);
    setState(() {
      _reminders[index] = updated;
    });
    await widget.storage.saveReminders(_reminders);
    if (updated.type == ReminderType.scheduledBill) {
      if (updated.isPaid) {
        await widget.notificationService.cancelReminder(updated.id);
      } else {
        await widget.notificationService.scheduleReminder(updated, _settings);
      }
    } else {
      await _loadData();
    }
  }

  Future<void> _deleteReminder(int index) async {
    final removed = _reminders[index];
    setState(() {
      _reminders.removeAt(index);
    });
    await widget.storage.saveReminders(_reminders);
    await widget.notificationService.cancelReminder(removed.id);
    await _loadData();
  }

  List<ReminderItem> get _filteredReminders {
    switch (_activeFilter) {
      case _ReminderFilter.all:
        return _reminders;
      case _ReminderFilter.scheduled:
        return _reminders.where((r) => r.type == ReminderType.scheduledBill).toList();
      case _ReminderFilter.limits:
        return _reminders.where((r) => r.type == ReminderType.spendingLimit).toList();
      case _ReminderFilter.savingsAndBalance:
        return _reminders.where((r) => r.type == ReminderType.lowBalance).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final savingsWallets = _wallets
        .where((w) => w.isActive && w.targetAmount != null && w.targetAmount! > 0)
        .toList();
    final showSmartAuto = _activeFilter == _ReminderFilter.all ||
        _activeFilter == _ReminderFilter.limits ||
        _activeFilter == _ReminderFilter.savingsAndBalance;
    final filtered = _filteredReminders;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Pengingat Keuangan',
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
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip('Semua', _ReminderFilter.all),
                  const SizedBox(width: 8),
                  _buildFilterChip('Jadwal', _ReminderFilter.scheduled),
                  const SizedBox(width: 8),
                  _buildFilterChip('Batas & Boros', _ReminderFilter.limits),
                  const SizedBox(width: 8),
                  _buildFilterChip('Tabungan & Saldo', _ReminderFilter.savingsAndBalance),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              if (showSmartAuto &&
                  ((_settings.autoOverspendingAlert &&
                          (_activeFilter == _ReminderFilter.all ||
                              _activeFilter == _ReminderFilter.limits)) ||
                      (_settings.autoSavingsMilestone &&
                          savingsWallets.isNotEmpty &&
                          (_activeFilter == _ReminderFilter.all ||
                              _activeFilter == _ReminderFilter.savingsAndBalance)))) ...[
                const Text(
                  'Pemantau Pintar Aktif',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                if (_settings.autoOverspendingAlert &&
                    (_activeFilter == _ReminderFilter.all ||
                        _activeFilter == _ReminderFilter.limits))
                  _buildOverspendingMonitorCard(),
                if (_settings.autoSavingsMilestone &&
                    savingsWallets.isNotEmpty &&
                    (_activeFilter == _ReminderFilter.all ||
                        _activeFilter == _ReminderFilter.savingsAndBalance))
                  ...savingsWallets.map(_buildSavingsMilestoneCard),
                const SizedBox(height: 16),
              ],

              const Text(
                'Daftar Aturan & Jadwal',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),

              if (filtered.isEmpty)
                Container(
                  key: const ValueKey('reminders_empty_state'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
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
                        'Belum Ada Pengingat Khusus',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Ketuk + Tambah Tagihan untuk membuat jadwal rutin, batas pengeluaran, atau pengingat saldo minimum.',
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
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, fIdx) {
                    final item = filtered[fIdx];
                    final realIdx = _reminders.indexWhere((r) => r.id == item.id);
                    return _buildReminderCard(item, realIdx);
                  },
                ),
            ],
            const SizedBox(height: 84),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, _ReminderFilter filter) {
    final selected = _activeFilter == filter;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _activeFilter = filter),
      selectedColor: AppColors.primary,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : AppColors.textSecondary,
      ),
      side: BorderSide(color: selected ? AppColors.primary : Colors.grey.shade300),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }

  Widget _buildOverspendingMonitorCard() {
    final isAlert = _evalResult.isOverspendingToday;
    final accent = isAlert ? Colors.redAccent : const Color(0xFF10B981);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isAlert ? Icons.warning_amber_rounded : Icons.verified_user_rounded,
              color: accent,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAlert ? 'Deteksi Boros: Pengeluaran Melonjak!' : 'Deteksi Boros Aktif (Aman)',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Hari ini: ${CurrencyFormatter.format(_evalResult.todayExpense)} • Rata-rata ${_evalResult.dailyAverageExpense > 0 ? CurrencyFormatter.format(_evalResult.dailyAverageExpense) : "belum cukup data"}/hr',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavingsMilestoneCard(WalletModel wallet) {
    final target = wallet.targetAmount ?? 1.0;
    final progress = (wallet.balance / target).clamp(0.0, 1.0);
    final pct = (progress * 100).toStringAsFixed(0);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.savings_rounded, size: 18, color: Color(0xFF10B981)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Target Tabungan: ${wallet.name}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                '$pct%',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF047857),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.grey.shade200,
              color: const Color(0xFF10B981),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${CurrencyFormatter.format(wallet.balance)} / ${CurrencyFormatter.format(target)} (notif 50%, 80%, 100%)',
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildReminderCard(ReminderItem item, int realIdx) {
    final status = _evalResult.ruleStatuses[item.id];
    final isLimit = item.type == ReminderType.spendingLimit;
    final isLowBal = item.type == ReminderType.lowBalance;
    final IconData icon = switch (item.type) {
      ReminderType.scheduledBill => Icons.notifications_active_rounded,
      ReminderType.spendingLimit => Icons.speed_rounded,
      ReminderType.lowBalance => Icons.account_balance_wallet_outlined,
    };

    final Color accent = (status?.isExceeded ?? false)
        ? Colors.redAccent
        : ((status?.isWarning ?? false) ? const Color(0xFFF59E0B) : AppColors.primary);

    return GestureDetector(
      onTap: realIdx == -1 ? null : () => _togglePaid(realIdx),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: (item.isPaid || !item.isEnabled)
                ? AppColors.border
                : accent.withValues(alpha: 0.35),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: (item.isPaid || !item.isEnabled)
                        ? AppColors.surfaceVariant
                        : accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    icon,
                    color: (item.isPaid || !item.isEnabled) ? AppColors.textSecondary : accent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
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
                          color: (item.isPaid || !item.isEnabled)
                              ? AppColors.textSecondary
                              : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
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
                          fontSize: 13.5,
                          color: (item.isPaid || !item.isEnabled)
                              ? AppColors.textSecondary
                              : accent,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    if (item.type == ReminderType.scheduledBill)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: item.isPaid ? AppColors.successLight : AppColors.warningLight,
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
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: item.isEnabled ? AppColors.primaryLight : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.isEnabled ? 'Aktif' : 'Nonaktif',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: item.isEnabled ? AppColors.primaryDark : Colors.grey.shade700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 4),
                if (realIdx != -1)
                  IconButton(
                    onPressed: () => _deleteReminder(realIdx),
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
            if (isLimit && status != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: status.progress,
                  minHeight: 7,
                  backgroundColor: Colors.grey.shade200,
                  color: accent,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                status.statusLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: status.isExceeded ? Colors.redAccent : AppColors.textSecondary,
                ),
              ),
            ],
            if (isLowBal && status != null) ...[
              const SizedBox(height: 8),
              Text(
                status.statusLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: status.isExceeded ? Colors.redAccent : AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AddReminderSheet extends StatefulWidget {
  final ReminderSettings settings;
  final List<CategoryModel> expenseCategories;
  final List<WalletModel> wallets;
  final Future<void> Function(ReminderItem item) onSave;

  const _AddReminderSheet({
    required this.settings,
    required this.expenseCategories,
    required this.wallets,
    required this.onSave,
  });

  @override
  State<_AddReminderSheet> createState() => _AddReminderSheetState();
}

class _AddReminderSheetState extends State<_AddReminderSheet> {
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  ReminderType _selectedType = ReminderType.scheduledBill;
  ReminderFrequency _selectedFreq = ReminderFrequency.monthly;
  String? _selectedCategoryId;
  String? _selectedWalletId;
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
                    'Tambah Pengingat Keuangan',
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
            DropdownButtonFormField<ReminderType>(
              key: const ValueKey('reminder_type_dropdown'),
              initialValue: _selectedType,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Jenis Pengingat',
                filled: true,
                fillColor: AppColors.surfaceVariant,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
              items: ReminderType.values.map((t) {
                return DropdownMenuItem<ReminderType>(
                  value: t,
                  child: Text(t.label),
                );
              }).toList(),
              onChanged: (next) {
                if (next != null) {
                  setState(() => _selectedType = next);
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('reminder_title_field'),
              controller: _titleController,
              decoration: InputDecoration(
                labelText: switch (_selectedType) {
                  ReminderType.scheduledBill => 'Nama Tagihan / Pengingat',
                  ReminderType.spendingLimit => 'Nama Batas Pengeluaran',
                  ReminderType.lowBalance => 'Nama Peringatan Saldo',
                },
                hintText: switch (_selectedType) {
                  ReminderType.scheduledBill => 'Misal: Cicilan Motor, Listrik, Kos',
                  ReminderType.spendingLimit => 'Misal: Batas Jajan Bulanan',
                  ReminderType.lowBalance => 'Misal: Saldo BCA Minimum',
                },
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
              inputFormatters: [ThousandSeparatorInputFormatter()],
              decoration: InputDecoration(
                labelText: switch (_selectedType) {
                  ReminderType.scheduledBill => 'Perkiraan Nominal (Rp)',
                  ReminderType.spendingLimit => 'Batas Maksimal (Rp)',
                  ReminderType.lowBalance => 'Batas Saldo Minimum (Rp)',
                },
                hintText: 'Misal: 500000',
                filled: true,
                fillColor: AppColors.surfaceVariant,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            if (_selectedType != ReminderType.lowBalance) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<ReminderFrequency>(
                key: const ValueKey('reminder_frequency_dropdown'),
                initialValue: _selectedFreq,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: _selectedType == ReminderType.spendingLimit
                      ? 'Periode Batas'
                      : 'Tipe Pengingat',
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
            ],
            if (_selectedType == ReminderType.spendingLimit) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                key: const ValueKey('reminder_category_dropdown'),
                initialValue: _selectedCategoryId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Kategori Pengeluaran',
                  filled: true,
                  fillColor: AppColors.surfaceVariant,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Semua Kategori Pengeluaran'),
                  ),
                  ...widget.expenseCategories.map(
                    (cat) => DropdownMenuItem<String?>(
                      value: cat.id,
                      child: Text(cat.name),
                    ),
                  ),
                ],
                onChanged: (next) => setState(() => _selectedCategoryId = next),
              ),
            ],
            if (_selectedType == ReminderType.lowBalance) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                key: const ValueKey('reminder_wallet_dropdown'),
                initialValue: _selectedWalletId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Dompet yang Dipantau',
                  filled: true,
                  fillColor: AppColors.surfaceVariant,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Total Semua Dompet Aktif'),
                  ),
                  ...widget.wallets.map(
                    (w) => DropdownMenuItem<String?>(
                      value: w.id,
                      child: Text(w.name),
                    ),
                  ),
                ],
                onChanged: (next) => setState(() => _selectedWalletId = next),
              ),
            ],
            if (_selectedType == ReminderType.scheduledBill) ...[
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
            ],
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
                  final catName = _selectedCategoryId == null
                      ? null
                      : widget.expenseCategories
                          .where((c) => c.id == _selectedCategoryId)
                          .firstOrNull
                          ?.name;
                  final walletName = _selectedWalletId == null
                      ? null
                      : widget.wallets
                          .where((w) => w.id == _selectedWalletId)
                          .firstOrNull
                          ?.name;

                  final newItem = ReminderItem(
                    id: 'rem_${DateTime.now().microsecondsSinceEpoch}',
                    title: title,
                    amount: amount,
                    frequency: _selectedFreq,
                    scheduledAt: _selectedDateTime,
                    type: _selectedType,
                    categoryId: _selectedCategoryId,
                    categoryName: catName,
                    walletId: _selectedWalletId,
                    walletName: walletName,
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
