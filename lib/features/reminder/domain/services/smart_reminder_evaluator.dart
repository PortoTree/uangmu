import '../../../../core/utils/currency_formatter.dart';
import '../../../transaction/domain/models/transaction_model.dart';
import '../../../wallet/domain/models/wallet_model.dart';
import '../../../category/domain/models/category_model.dart';
import '../../data/services/reminder_storage.dart';

class SmartAlertNotification {
  final String cooldownKey;
  final String reminderId;
  final String title;
  final String body;
  final DateTime triggeredAt;

  const SmartAlertNotification({
    required this.cooldownKey,
    required this.reminderId,
    required this.title,
    required this.body,
    required this.triggeredAt,
  });
}

class RuleEvaluationStatus {
  final String reminderId;
  final double currentValue;
  final double targetValue;
  final bool isWarning;
  final bool isExceeded;
  final String statusLabel;

  const RuleEvaluationStatus({
    required this.reminderId,
    required this.currentValue,
    required this.targetValue,
    this.isWarning = false,
    this.isExceeded = false,
    required this.statusLabel,
  });

  double get progress =>
      targetValue > 0 ? (currentValue / targetValue).clamp(0.0, 1.0) : 0.0;
}

class SmartEvaluationResult {
  final List<SmartAlertNotification> alerts;
  final Set<String> updatedTriggeredKeys;
  final Map<String, RuleEvaluationStatus> ruleStatuses;
  final double todayExpense;
  final double dailyAverageExpense;
  final bool isOverspendingToday;

  const SmartEvaluationResult({
    this.alerts = const [],
    this.updatedTriggeredKeys = const {},
    this.ruleStatuses = const {},
    this.todayExpense = 0.0,
    this.dailyAverageExpense = 0.0,
    this.isOverspendingToday = false,
  });
}

class SmartReminderEvaluator {
  const SmartReminderEvaluator();

  SmartEvaluationResult evaluate({
    required List<ReminderItem> reminders,
    required ReminderSettings settings,
    required List<WalletModel> wallets,
    required List<TransactionModel> transactions,
    required Set<String> triggeredKeys,
    List<CategoryRuleModel> categoryRules = const [],
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowStart = todayStart.add(const Duration(days: 1));
    final monthStart = DateTime(now.year, now.month, 1);
    final weekStart = todayStart.subtract(Duration(days: now.weekday - 1));

    final dayKey =
        '${now.year}${now.month.toString().padLeft(2, "0")}${now.day.toString().padLeft(2, "0")}';
    final monthKey = '${now.year}${now.month.toString().padLeft(2, "0")}';
    final weekKey =
        '${weekStart.year}${weekStart.month.toString().padLeft(2, "0")}${weekStart.day.toString().padLeft(2, "0")}';

    final updatedKeys = Set<String>.from(triggeredKeys);
    final alerts = <SmartAlertNotification>[];
    final statuses = <String, RuleEvaluationStatus>{};

    final activeWallets = wallets.where((w) => w.isActive).toList();
    final expenseTxs = transactions.where((tx) => tx.isExpense && !tx.isTransfer).toList();

    // 1. Evaluate custom rules: spendingLimit & lowBalance
    for (final rule in reminders) {
      if (!rule.isEnabled) continue;

      if (rule.type == ReminderType.spendingLimit && rule.amount > 0) {
        final (periodStart, periodKey) = switch (rule.frequency) {
          ReminderFrequency.daily => (todayStart, dayKey),
          ReminderFrequency.weekly => (weekStart, weekKey),
          ReminderFrequency.monthly => (monthStart, monthKey),
        };

        final spent = expenseTxs.where((tx) {
          final inRange = !tx.transactionDate.isBefore(periodStart) &&
              tx.transactionDate.isBefore(tomorrowStart);
          if (!inRange) return false;
          if (rule.categoryId != null && rule.categoryId!.isNotEmpty) {
            return tx.categoryId == rule.categoryId;
          }
          return true;
        }).fold<double>(0.0, (sum, tx) => sum + tx.amount);

        final pct = (spent / rule.amount) * 100;
        final isExceeded = spent >= rule.amount;
        final isWarning = !isExceeded && pct >= 80;

        statuses[rule.id] = RuleEvaluationStatus(
          reminderId: rule.id,
          currentValue: spent,
          targetValue: rule.amount,
          isWarning: isWarning,
          isExceeded: isExceeded,
          statusLabel:
              '${CurrencyFormatter.format(spent)} / ${CurrencyFormatter.format(rule.amount)} (${pct.toStringAsFixed(0)}%)',
        );

        if (isExceeded) {
          final key = '${rule.id}_100_$periodKey';
          if (!updatedKeys.contains(key)) {
            updatedKeys.add(key);
            alerts.add(
              SmartAlertNotification(
                cooldownKey: key,
                reminderId: rule.id,
                title: 'Batas Terlewati: ${rule.title}',
                body:
                    'Pengeluaran sudah ${CurrencyFormatter.format(spent)} dari batas ${CurrencyFormatter.format(rule.amount)} (${pct.toStringAsFixed(0)}%).',
                triggeredAt: now,
              ),
            );
          }
        } else if (isWarning) {
          final key = '${rule.id}_80_$periodKey';
          if (!updatedKeys.contains(key)) {
            updatedKeys.add(key);
            alerts.add(
              SmartAlertNotification(
                cooldownKey: key,
                reminderId: rule.id,
                title: 'Mendekati Batas (${pct.toStringAsFixed(0)}%): ${rule.title}',
                body:
                    'Sudah terpakai ${CurrencyFormatter.format(spent)} dari batas ${CurrencyFormatter.format(rule.amount)}.',
                triggeredAt: now,
              ),
            );
          }
        }
      } else if (rule.type == ReminderType.lowBalance && rule.amount > 0) {
        double currentBalance = 0.0;
        if (rule.walletId != null && rule.walletId!.isNotEmpty) {
          final match = activeWallets.where((w) => w.id == rule.walletId).firstOrNull;
          if (match == null) continue;
          currentBalance = match.balance;
        } else {
          currentBalance = activeWallets.fold<double>(0.0, (s, w) => s + w.balance);
        }

        final isLow = currentBalance <= rule.amount;
        statuses[rule.id] = RuleEvaluationStatus(
          reminderId: rule.id,
          currentValue: currentBalance,
          targetValue: rule.amount,
          isWarning: isLow,
          isExceeded: isLow,
          statusLabel:
              'Saldo saat ini ${CurrencyFormatter.format(currentBalance)} (Min ${CurrencyFormatter.format(rule.amount)})',
        );

        if (isLow) {
          final key = '${rule.id}_low_$dayKey';
          if (!updatedKeys.contains(key)) {
            updatedKeys.add(key);
            alerts.add(
              SmartAlertNotification(
                cooldownKey: key,
                reminderId: rule.id,
                title: 'Saldo Menipis: ${rule.title}',
                body:
                    'Saldo tersisa ${CurrencyFormatter.format(currentBalance)} (di bawah batas ${CurrencyFormatter.format(rule.amount)}).',
                triggeredAt: now,
              ),
            );
          }
        }
      }
    }

    // 2. Evaluate category child rules configured in Kelola Kategori
    for (final rule in categoryRules) {
      if (!rule.isActive || rule.type != 'expense' || rule.nominal <= 0) continue;

      final (periodStart, periodKey) = switch (rule.period) {
        'daily' => (todayStart, dayKey),
        'weekly' => (weekStart, weekKey),
        _ => (monthStart, monthKey),
      };

      final spent = expenseTxs.where((tx) {
        if (tx.transactionDate.isBefore(periodStart) ||
            !tx.transactionDate.isBefore(tomorrowStart)) {
          return false;
        }
        final normalizedLabel = rule.label.toLowerCase().trim();
        final matchesChild = normalizedLabel.isNotEmpty && (
          (tx.notes ?? '').toLowerCase().contains(normalizedLabel) ||
          (tx.rawVoiceTranscript ?? '').toLowerCase().contains(normalizedLabel)
        );
        return tx.categoryId == rule.parentCategoryId && matchesChild;
      }).fold<double>(0.0, (sum, tx) => sum + tx.amount);

      final pct = spent / rule.nominal * 100;
      final isExceeded = spent >= rule.nominal;
      final statusKey = '${rule.id}_${isExceeded ? 100 : 80}_${periodKey}';
      statuses[rule.id] = RuleEvaluationStatus(
        reminderId: rule.id,
        currentValue: spent,
        targetValue: rule.nominal,
        isWarning: !isExceeded && pct >= 80,
        isExceeded: isExceeded,
        statusLabel:
            '${CurrencyFormatter.format(spent)} / ${CurrencyFormatter.format(rule.nominal)} (${pct.toStringAsFixed(0)}%)',
      );

      if ((isExceeded || pct >= 80) && !updatedKeys.contains(statusKey)) {
        updatedKeys.add(statusKey);
        alerts.add(
          SmartAlertNotification(
            cooldownKey: statusKey,
            reminderId: rule.id,
            title: isExceeded
                ? 'Batas Terlewati: ${rule.label}'
                : 'Mendekati Batas (${pct.toStringAsFixed(0)}%): ${rule.label}',
            body:
                'Pengeluaran sudah ${CurrencyFormatter.format(spent)} dari maksimal ${CurrencyFormatter.format(rule.nominal)}.',
            triggeredAt: now,
          ),
        );
      }
    }

    // 3. Auto-detect overspending spike today vs prior daily average
    double todayExpense = 0.0;
    final priorByDay = <String, double>{};
    for (final tx in expenseTxs) {
      final d = DateTime(tx.transactionDate.year, tx.transactionDate.month, tx.transactionDate.day);
      if (d == todayStart) {
        todayExpense += tx.amount;
      } else if (!d.isBefore(monthStart) && d.isBefore(todayStart)) {
        final k = '${d.year}-${d.month}-${d.day}';
        priorByDay[k] = (priorByDay[k] ?? 0.0) + tx.amount;
      }
    }

    final priorTotal = priorByDay.values.fold<double>(0.0, (s, v) => s + v);
    final dailyAvg = priorByDay.isNotEmpty ? priorTotal / priorByDay.length : 0.0;
    final spikeMultiplier = 1.0 + (settings.overspendingSpikePercent / 100.0);
    final isOverspending = settings.autoOverspendingAlert &&
        priorByDay.length >= 2 &&
        dailyAvg >= 10000 &&
        todayExpense >= 50000 &&
        todayExpense > dailyAvg * spikeMultiplier;

    if (isOverspending) {
      final key = 'auto_overspending_$dayKey';
      if (!updatedKeys.contains(key)) {
        updatedKeys.add(key);
        final pctAbove = (((todayExpense - dailyAvg) / dailyAvg) * 100).toStringAsFixed(0);
        alerts.add(
          SmartAlertNotification(
            cooldownKey: key,
            reminderId: 'auto_overspending',
            title: 'Peringatan Boros Hari Ini!',
            body:
                'Pengeluaran hari ini ${CurrencyFormatter.format(todayExpense)} ($pctAbove% lebih tinggi dari rata-rata harian ${CurrencyFormatter.format(dailyAvg)}).',
            triggeredAt: now,
          ),
        );
      }
    }

    // 3. Auto-detect savings goal milestones (50%, 80%, 100%)
    if (settings.autoSavingsMilestone) {
      for (final wallet in activeWallets) {
        final target = wallet.targetAmount;
        if (target == null || target <= 0) continue;
        final pct = (wallet.balance / target) * 100;
        int? reachedMilestone;
        for (final m in const [100, 80, 50]) {
          if (pct >= m) {
            reachedMilestone = m;
            break;
          }
        }
        if (reachedMilestone == null) continue;

        final key = 'savings_${wallet.id}_m$reachedMilestone';
        if (!updatedKeys.contains(key)) {
          updatedKeys.add(key);
          alerts.add(
            SmartAlertNotification(
              cooldownKey: key,
              reminderId: 'auto_savings_${wallet.id}',
              title: reachedMilestone >= 100
                  ? 'Target Tabungan Tercapai! 🎉'
                  : 'Target Tabungan Capai $reachedMilestone%!',
              body:
                  'Dompet ${wallet.name} sudah terkumpul ${CurrencyFormatter.format(wallet.balance)} (${pct.toStringAsFixed(0)}% dari ${CurrencyFormatter.format(target)}).',
              triggeredAt: now,
            ),
          );
        }
      }
    }

    return SmartEvaluationResult(
      alerts: alerts,
      updatedTriggeredKeys: updatedKeys,
      ruleStatuses: statuses,
      todayExpense: todayExpense,
      dailyAverageExpense: dailyAvg,
      isOverspendingToday: isOverspending,
    );
  }
}
