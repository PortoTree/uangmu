import 'package:uangmu/core/utils/currency_formatter.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/transaction/domain/repositories/transaction_repository.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';

class WalletSnapshotSummary {
  final String id;
  final String name;
  final String type;
  final double balance;
  final double? targetAmount;
  final bool isDefault;

  const WalletSnapshotSummary({
    required this.id,
    required this.name,
    required this.type,
    required this.balance,
    this.targetAmount,
    this.isDefault = false,
  });

  double get remainingTarget {
    if (targetAmount == null || targetAmount! <= 0) return 0.0;
    return (targetAmount! - balance).clamp(0.0, targetAmount!);
  }

  double get progressPercent {
    if (targetAmount == null || targetAmount! <= 0) return 0.0;
    return ((balance / targetAmount!) * 100).clamp(0.0, 100.0);
  }
}

class CategorySnapshotSummary {
  final String name;
  final double amount;
  final double percentage;

  const CategorySnapshotSummary({
    required this.name,
    required this.amount,
    required this.percentage,
  });
}

class FinancialSnapshot {
  final DateTime referenceDate;
  final double totalBalance;
  final List<WalletSnapshotSummary> walletSummaries;
  final double currentMonthIncome;
  final double currentMonthExpense;
  final double currentMonthNet;
  final double previousMonthIncome;
  final double previousMonthExpense;
  final double dailyAverageExpense;
  final int daysRemainingInMonth;
  final List<CategorySnapshotSummary> topExpenseCategories;
  final List<TransactionModel> recentTransactions;

  const FinancialSnapshot({
    required this.referenceDate,
    required this.totalBalance,
    required this.walletSummaries,
    required this.currentMonthIncome,
    required this.currentMonthExpense,
    required this.currentMonthNet,
    required this.previousMonthIncome,
    required this.previousMonthExpense,
    required this.dailyAverageExpense,
    required this.daysRemainingInMonth,
    required this.topExpenseCategories,
    required this.recentTransactions,
  });

  String toPromptText() {
    final buf = StringBuffer();
    buf.writeln('=== SNAPSHOT KEUANGAN AKTUAL USER (${_fmtDate(referenceDate)}) ===');
    buf.writeln('Total Saldo Aktif: ${CurrencyFormatter.format(totalBalance)}');

    if (walletSummaries.isEmpty) {
      buf.writeln('Dompet: (Belum ada dompet)');
    } else {
      buf.writeln('Daftar Dompet:');
      for (final w in walletSummaries) {
        final tags = <String>[w.type];
        if (w.isDefault) tags.add('Utama');
        if (w.targetAmount != null && w.targetAmount! > 0) {
          tags.add(
            'Target ${CurrencyFormatter.format(w.targetAmount!)} '
            '(${w.progressPercent.toStringAsFixed(0)}%, kurang ${CurrencyFormatter.format(w.remainingTarget)})',
          );
        }
        buf.writeln('- ${w.name} [${tags.join(", ")}]: ${CurrencyFormatter.format(w.balance)}');
      }
    }

    buf.writeln(
      'Cashflow Bulan Ini: Masuk ${CurrencyFormatter.format(currentMonthIncome)} | '
      'Keluar ${CurrencyFormatter.format(currentMonthExpense)} | '
      'Net ${CurrencyFormatter.format(currentMonthNet)} | '
      'Rata-rata harian ${CurrencyFormatter.format(dailyAverageExpense)}/hr | '
      'Sisa $daysRemainingInMonth hari',
    );
    buf.writeln(
      'Bulan Lalu: Masuk ${CurrencyFormatter.format(previousMonthIncome)} | '
      'Keluar ${CurrencyFormatter.format(previousMonthExpense)}',
    );

    if (topExpenseCategories.isNotEmpty) {
      final cats = topExpenseCategories
          .map(
            (c) => '${c.name} ${CurrencyFormatter.format(c.amount)} (${c.percentage.toStringAsFixed(0)}%)',
          )
          .join('; ');
      buf.writeln('Top Kategori Pengeluaran Bulan Ini: $cats');
    }

    if (recentTransactions.isNotEmpty) {
      buf.writeln('15 Transaksi Terakhir (gunakan id jika user minta edit/hapus):');
      for (final tx in recentTransactions) {
        final dateStr = _fmtDate(tx.transactionDate);
        final walletLabel = tx.isTransfer
            ? '${tx.wallet?.name ?? "?"}->${tx.targetWallet?.name ?? "?"}'
            : (tx.wallet?.name ?? '?');
        final catLabel = tx.isTransfer ? 'Swap/Pindah' : (tx.category?.name ?? 'Lainnya');
        final noteLabel = (tx.notes != null && tx.notes!.isNotEmpty) ? tx.notes! : catLabel;
        buf.writeln(
          '- [id=${tx.id}] $dateStr | ${tx.type} | ${CurrencyFormatter.format(tx.amount)} | '
          '$noteLabel | $catLabel | $walletLabel',
        );
      }
    }

    return buf.toString().trim();
  }

  static String _fmtDate(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }
}

class FinancialSnapshotBuilder {
  const FinancialSnapshotBuilder();

  Future<FinancialSnapshot> buildFromRepository({
    required List<WalletModel> wallets,
    required TransactionRepository transactionRepository,
    DateTime? referenceDate,
  }) async {
    final now = referenceDate ?? DateTime.now();
    final prevMonthStart = DateTime(now.year, now.month - 1, 1);
    final transactions = await transactionRepository.queryTransactions(
      startDate: prevMonthStart,
      limit: 5000,
    );
    final recent = await transactionRepository.getRecentTransactions(limit: 15);

    // Merge recent (in case older than prevMonthStart) preserving unique ids
    final mergedById = <String, TransactionModel>{};
    for (final tx in transactions) {
      mergedById[tx.id] = tx;
    }
    for (final tx in recent) {
      mergedById.putIfAbsent(tx.id, () => tx);
    }

    return build(
      wallets: wallets,
      transactions: mergedById.values.toList(),
      referenceDate: now,
    );
  }

  FinancialSnapshot build({
    required List<WalletModel> wallets,
    required List<TransactionModel> transactions,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final currentMonthStart = DateTime(now.year, now.month, 1);
    final nextMonthStart = DateTime(now.year, now.month + 1, 1);
    final prevMonthStart = DateTime(now.year, now.month - 1, 1);
    final daysInCurrentMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysRemaining = (daysInCurrentMonth - now.day).clamp(0, 31);

    final activeWallets = wallets.where((w) => w.isActive).toList();
    final totalBalance = activeWallets.fold<double>(0.0, (sum, w) => sum + w.balance);
    final walletSummaries = activeWallets
        .map(
          (w) => WalletSnapshotSummary(
            id: w.id,
            name: w.name,
            type: w.type,
            balance: w.balance,
            targetAmount: w.targetAmount,
            isDefault: w.isDefault,
          ),
        )
        .toList();

    double currentIncome = 0.0;
    double currentExpense = 0.0;
    double prevIncome = 0.0;
    double prevExpense = 0.0;
    final categoryTotals = <String, double>{};

    for (final tx in transactions) {
      // Transfers (Swap/Pindah) never inflate expense/income metrics.
      if (tx.isTransfer) continue;

      final dt = tx.transactionDate;
      final isCurrentMonth = !dt.isBefore(currentMonthStart) && dt.isBefore(nextMonthStart);
      final isPrevMonth = !dt.isBefore(prevMonthStart) && dt.isBefore(currentMonthStart);

      if (isCurrentMonth) {
        if (tx.isIncome) {
          currentIncome += tx.amount;
        } else if (tx.isExpense) {
          currentExpense += tx.amount;
          final catName = tx.category?.name ?? 'Lainnya';
          categoryTotals[catName] = (categoryTotals[catName] ?? 0.0) + tx.amount;
        }
      } else if (isPrevMonth) {
        if (tx.isIncome) {
          prevIncome += tx.amount;
        } else if (tx.isExpense) {
          prevExpense += tx.amount;
        }
      }
    }

    final sortedCats = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topCategories = sortedCats.take(5).map((entry) {
      final pct = currentExpense > 0 ? (entry.value / currentExpense) * 100 : 0.0;
      return CategorySnapshotSummary(
        name: entry.key,
        amount: entry.value,
        percentage: pct,
      );
    }).toList();

    final sortedRecent = List<TransactionModel>.from(transactions)
      ..sort((a, b) => b.transactionDate.compareTo(a.transactionDate));

    return FinancialSnapshot(
      referenceDate: now,
      totalBalance: totalBalance,
      walletSummaries: walletSummaries,
      currentMonthIncome: currentIncome,
      currentMonthExpense: currentExpense,
      currentMonthNet: currentIncome - currentExpense,
      previousMonthIncome: prevIncome,
      previousMonthExpense: prevExpense,
      dailyAverageExpense: currentExpense / (now.day > 0 ? now.day : 1),
      daysRemainingInMonth: daysRemaining,
      topExpenseCategories: topCategories,
      recentTransactions: sortedRecent.take(15).toList(),
    );
  }
}
