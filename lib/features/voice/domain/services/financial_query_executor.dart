import 'package:uangmu/core/utils/currency_formatter.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/transaction/domain/repositories/transaction_repository.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import '../models/parsed_voice_result.dart';

class FinancialQueryResult {
  final double totalAmount;
  final double totalIncome;
  final double totalExpense;
  final int transactionCount;
  final double? previousPeriodAmount;
  final String periodLabel;
  final String summaryText;
  final List<TransactionModel> matchingTransactions;
  final AiVisualCardData visualCard;

  const FinancialQueryResult({
    required this.totalAmount,
    required this.totalIncome,
    required this.totalExpense,
    required this.transactionCount,
    this.previousPeriodAmount,
    required this.periodLabel,
    required this.summaryText,
    required this.matchingTransactions,
    required this.visualCard,
  });

  String toFactsPromptText() {
    final buf = StringBuffer();
    buf.writeln('=== HASIL QUERY DATABASE LOKAL AKTUAL ===');
    buf.writeln('Periode: $periodLabel');
    buf.writeln('Jumlah transaksi cocok: $transactionCount');
    buf.writeln('Total sesuai metrik: ${CurrencyFormatter.format(totalAmount)}');
    if (totalIncome > 0 || totalExpense > 0) {
      buf.writeln(
        'Cashflow periode: Pemasukan ${CurrencyFormatter.format(totalIncome)} | '
        'Pengeluaran ${CurrencyFormatter.format(totalExpense)}',
      );
    }
    if (previousPeriodAmount != null) {
      buf.writeln('Periode sebelumnya (perbandingan): ${CurrencyFormatter.format(previousPeriodAmount!)}');
    }
    if (matchingTransactions.isNotEmpty) {
      buf.writeln('Transaksi teratas:');
      for (final tx in matchingTransactions.take(8)) {
        final d = tx.transactionDate;
        final dateStr =
            '${d.year}-${d.month.toString().padLeft(2, "0")}-${d.day.toString().padLeft(2, "0")}';
        final label = (tx.notes != null && tx.notes!.isNotEmpty)
            ? tx.notes!
            : (tx.category?.name ?? tx.type);
        buf.writeln('- $dateStr | $label | ${CurrencyFormatter.format(tx.amount)}');
      }
    }
    return buf.toString().trim();
  }
}

class FinancialQueryExecutor {
  const FinancialQueryExecutor();

  Future<FinancialQueryResult> execute({
    required FinancialQueryParam params,
    required TransactionRepository transactionRepository,
    required List<WalletModel> wallets,
    List<CategoryModel> categories = const [],
    DateTime? referenceDate,
  }) async {
    final now = referenceDate ?? DateTime.now();
    final metric = (params.metric ?? 'total_expense').toLowerCase().trim();

    if (metric == 'balance' && (params.keyword == null || params.keyword!.isEmpty)) {
      return _executeBalanceQuery(params: params, wallets: wallets);
    }

    if (metric == 'savings_progress') {
      return _executeSavingsQuery(wallets: wallets);
    }

    final range = _resolveDateRange(params, now);
    final walletId = _resolveWalletId(params.wallet, wallets);
    final categoryId = _resolveCategoryId(params.category, categories);

    final typeFilter = switch (metric) {
      'total_expense' || 'top_categories' => 'expense',
      'total_income' => 'income',
      _ => null,
    };

    var rows = await transactionRepository.queryTransactions(
      startDate: range.start,
      endDate: range.end,
      walletId: walletId,
      categoryId: categoryId,
      type: typeFilter,
      keyword: params.keyword,
      limit: 5000,
    );

    if (typeFilter != 'transfer') {
      rows = rows.where((tx) => !tx.isTransfer).toList();
    }

    // If category name wasn't found in categories list (e.g., empty categories), filter by category name on rows
    if (categoryId == null && params.category != null && params.category!.trim().isNotEmpty) {
      final needle = params.category!.trim().toLowerCase();
      rows = rows.where((tx) {
        final cName = tx.category?.name.toLowerCase() ?? '';
        final notes = tx.notes?.toLowerCase() ?? '';
        return cName.contains(needle) || notes.contains(needle);
      }).toList();
    }

    double incomeSum = 0.0;
    double expenseSum = 0.0;
    final categoryTotals = <String, double>{};

    for (final tx in rows) {
      if (tx.isTransfer) continue;
      if (tx.isIncome) {
        incomeSum += tx.amount;
        if (metric == 'total_income') {
          final catName = tx.category?.name ?? 'Lainnya';
          categoryTotals[catName] = (categoryTotals[catName] ?? 0.0) + tx.amount;
        }
      } else if (tx.isExpense) {
        expenseSum += tx.amount;
        if (metric != 'total_income') {
          final catName = tx.category?.name ?? 'Lainnya';
          categoryTotals[catName] = (categoryTotals[catName] ?? 0.0) + tx.amount;
        }
      }
    }

    final double totalAmount = switch (metric) {
      'total_income' => incomeSum,
      'cashflow' => incomeSum - expenseSum,
      _ => expenseSum > 0 ? expenseSum : incomeSum,
    };

    double? previousPeriodAmount;
    if (range.prevStart != null && range.prevEnd != null) {
      var prevRows = await transactionRepository.queryTransactions(
        startDate: range.prevStart,
        endDate: range.prevEnd,
        walletId: walletId,
        categoryId: categoryId,
        type: typeFilter,
        keyword: params.keyword,
        limit: 5000,
      );
      if (typeFilter != 'transfer') {
        prevRows = prevRows.where((tx) => !tx.isTransfer).toList();
      }
      if (categoryId == null && params.category != null && params.category!.trim().isNotEmpty) {
        final needle = params.category!.trim().toLowerCase();
        prevRows = prevRows.where((tx) {
          final cName = tx.category?.name.toLowerCase() ?? '';
          final notes = tx.notes?.toLowerCase() ?? '';
          return cName.contains(needle) || notes.contains(needle);
        }).toList();
      }
      double prevSum = 0.0;
      for (final tx in prevRows) {
        if (tx.isTransfer) continue;
        if (metric == 'total_income' && tx.isIncome) {
          prevSum += tx.amount;
        } else if (metric != 'total_income' && tx.isExpense) {
          prevSum += tx.amount;
        }
      }
      previousPeriodAmount = prevSum;
    }

    final AiVisualCardData visualCard;
    if (metric == 'cashflow') {
      visualCard = AiVisualCardData(
        type: AiVisualCardType.cashflowSummary,
        title: 'Ringkasan Cashflow (${range.label})',
        subtitle: params.wallet != null ? 'Dompet: ${params.wallet}' : null,
        totalIncome: incomeSum,
        totalExpense: expenseSum,
        netCashflow: incomeSum - expenseSum,
        previousExpense: previousPeriodAmount,
      );
    } else if ((params.keyword != null && params.keyword!.trim().isNotEmpty) ||
        metric == 'transaction_list') {
      visualCard = AiVisualCardData(
        type: AiVisualCardType.transactionList,
        title: params.keyword?.isNotEmpty == true
            ? 'Hasil Pencarian "${params.keyword}"'
            : 'Daftar Transaksi (${range.label})',
        subtitle: '${rows.length} transaksi • Total ${CurrencyFormatter.format(totalAmount)}',
        totalExpense: expenseSum,
        totalIncome: incomeSum,
        items: rows.take(6).map((tx) {
          final label = (tx.notes != null && tx.notes!.isNotEmpty)
              ? tx.notes!
              : (tx.isTransfer ? 'Swap/Pindah' : (tx.category?.name ?? 'Transaksi'));
          return AiVisualCardItem(
            label: label,
            amount: tx.amount,
            subtitle: tx.wallet?.name,
            type: tx.type,
          );
        }).toList(),
      );
    } else {
      final sortedCats = categoryTotals.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      visualCard = AiVisualCardData(
        type: AiVisualCardType.categoryBreakdown,
        title: metric == 'total_income'
            ? 'Pemasukan (${range.label})'
            : 'Rincian Pengeluaran (${range.label})',
        subtitle: '${rows.length} transaksi • Total ${CurrencyFormatter.format(totalAmount)}',
        totalExpense: expenseSum,
        totalIncome: incomeSum,
        previousExpense: previousPeriodAmount,
        items: sortedCats.take(5).map((entry) {
          final baseSum = metric == 'total_income' ? incomeSum : expenseSum;
          final base = baseSum > 0 ? baseSum : 1.0;
          return AiVisualCardItem(
            label: entry.key,
            amount: entry.value,
            percentage: (entry.value / base) * 100,
            type: metric == 'total_income' ? 'income' : 'expense',
          );
        }).toList(),
      );
    }

    final String summaryText;
    if (rows.isEmpty) {
      summaryText =
          'Tidak ditemukan transaksi pada periode ${range.label}${params.keyword?.isNotEmpty == true ? ' untuk "${params.keyword}"' : ''}.';
    } else if (metric == 'cashflow') {
      summaryText =
          'Cashflow (${range.label}): Masuk ${CurrencyFormatter.format(incomeSum)}, '
          'Keluar ${CurrencyFormatter.format(expenseSum)}, '
          'Net ${totalAmount >= 0 ? "+" : "-"}${CurrencyFormatter.format(totalAmount.abs())} (${rows.length} transaksi).';
    } else if (metric == 'transaction_list') {
      summaryText =
          'Ditemukan ${rows.length} transaksi (${range.label}) dengan total nominal ${CurrencyFormatter.format(totalAmount)}.';
    } else {
      summaryText =
          'Total ${metric == "total_income" ? "pemasukan" : "pengeluaran"} (${range.label}) adalah ${CurrencyFormatter.format(totalAmount)} dari ${rows.length} transaksi.';
    }

    return FinancialQueryResult(
      totalAmount: totalAmount,
      totalIncome: incomeSum,
      totalExpense: expenseSum,
      transactionCount: rows.length,
      previousPeriodAmount: previousPeriodAmount,
      periodLabel: range.label,
      summaryText: summaryText,
      matchingTransactions: rows,
      visualCard: visualCard,
    );
  }

  FinancialQueryResult _executeBalanceQuery({
    required FinancialQueryParam params,
    required List<WalletModel> wallets,
  }) {
    final active = wallets.where((w) => w.isActive).toList();
    final filtered = (params.wallet != null && params.wallet!.trim().isNotEmpty)
        ? active
            .where((w) => w.name.toLowerCase().contains(params.wallet!.trim().toLowerCase()))
            .toList()
        : active;

    final targetList = filtered.isNotEmpty ? filtered : active;
    final total = targetList.fold<double>(0.0, (sum, w) => sum + w.balance);

    return FinancialQueryResult(
      totalAmount: total,
      totalIncome: 0,
      totalExpense: 0,
      transactionCount: targetList.length,
      periodLabel: 'Saat Ini',
      summaryText: 'Total saldo aktif kamu saat ini adalah ${CurrencyFormatter.format(total)}.',
      matchingTransactions: const [],
      visualCard: AiVisualCardData(
        type: AiVisualCardType.balanceSummary,
        title: 'Ringkasan Saldo Dompet',
        subtitle: '${targetList.length} dompet aktif',
        totalBalance: total,
        items: targetList
            .map(
              (w) => AiVisualCardItem(
                label: w.name,
                amount: w.balance,
                secondaryAmount: w.targetAmount,
                subtitle: w.type,
                type: w.type,
              ),
            )
            .toList(),
      ),
    );
  }

  FinancialQueryResult _executeSavingsQuery({required List<WalletModel> wallets}) {
    final savings = wallets.where((w) => w.isActive && w.isSavings).toList();
    final total = savings.fold<double>(0.0, (sum, w) => sum + w.balance);

    return FinancialQueryResult(
      totalAmount: total,
      totalIncome: 0,
      totalExpense: 0,
      transactionCount: savings.length,
      periodLabel: 'Saat Ini',
      summaryText: savings.isEmpty
          ? 'Kamu belum memiliki dompet tabungan.'
          : 'Total saldo di ${savings.length} dompet tabungan adalah ${CurrencyFormatter.format(total)}.',
      matchingTransactions: const [],
      visualCard: AiVisualCardData(
        type: AiVisualCardType.savingsProgress,
        title: 'Progres Target Tabungan',
        subtitle: '${savings.length} tabungan aktif',
        totalBalance: total,
        items: savings
            .map(
              (w) => AiVisualCardItem(
                label: w.name,
                amount: w.balance,
                secondaryAmount: w.targetAmount,
                percentage: w.savingsProgress * 100,
                type: 'savings',
              ),
            )
            .toList(),
      ),
    );
  }

  String? _resolveWalletId(String? walletHint, List<WalletModel> wallets) {
    if (walletHint == null || walletHint.trim().isEmpty) return null;
    final needle = walletHint.trim().toLowerCase();
    for (final w in wallets) {
      final name = w.name.toLowerCase();
      if (name == needle || name.contains(needle) || needle.contains(name)) {
        return w.id;
      }
    }
    return null;
  }

  String? _resolveCategoryId(String? categoryHint, List<CategoryModel> categories) {
    if (categoryHint == null || categoryHint.trim().isEmpty || categories.isEmpty) return null;
    final needle = categoryHint.trim().toLowerCase();
    for (final c in categories) {
      final name = c.name.toLowerCase();
      if (name == needle || name.contains(needle) || needle.contains(name)) {
        return c.id;
      }
    }
    return null;
  }

  _DateRangeResult _resolveDateRange(FinancialQueryParam params, DateTime now) {
    final parsedStart =
        params.startDate != null ? DateTime.tryParse(params.startDate!.trim()) : null;
    final parsedEnd = params.endDate != null ? DateTime.tryParse(params.endDate!.trim()) : null;
    if (parsedStart != null && parsedEnd != null) {
      final start = DateTime(parsedStart.year, parsedStart.month, parsedStart.day);
      final end = DateTime(parsedEnd.year, parsedEnd.month, parsedEnd.day, 23, 59, 59, 999);
      return _DateRangeResult(
        start: start,
        end: end,
        label: '${params.startDate} s.d. ${params.endDate}',
      );
    }

    final period = (params.period ?? 'current_month').toLowerCase().trim();
    switch (period) {
      case 'today':
        return _DateRangeResult(
          start: DateTime(now.year, now.month, now.day),
          end: DateTime(now.year, now.month, now.day, 23, 59, 59, 999),
          prevStart: DateTime(now.year, now.month, now.day - 1),
          prevEnd: DateTime(now.year, now.month, now.day - 1, 23, 59, 59, 999),
          label: 'Hari Ini',
        );
      case 'current_week':
        final weekdayOffset = now.weekday - 1;
        final weekStart = DateTime(now.year, now.month, now.day - weekdayOffset);
        final weekEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        return _DateRangeResult(
          start: weekStart,
          end: weekEnd,
          prevStart: weekStart.subtract(const Duration(days: 7)),
          prevEnd: weekStart.subtract(const Duration(milliseconds: 1)),
          label: 'Minggu Ini',
        );
      case 'last_month':
        final lastStart = DateTime(now.year, now.month - 1, 1);
        final lastEnd = DateTime(now.year, now.month, 0, 23, 59, 59, 999);
        final twoMonthsStart = DateTime(now.year, now.month - 2, 1);
        final twoMonthsEnd = DateTime(now.year, now.month - 1, 0, 23, 59, 59, 999);
        return _DateRangeResult(
          start: lastStart,
          end: lastEnd,
          prevStart: twoMonthsStart,
          prevEnd: twoMonthsEnd,
          label: 'Bulan Lalu',
        );
      case 'all_time':
        return _DateRangeResult(
          start: null,
          end: null,
          label: 'Semua Waktu',
        );
      case 'current_month':
      default:
        final currStart = DateTime(now.year, now.month, 1);
        final currEnd = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
        final prevStart = DateTime(now.year, now.month - 1, 1);
        final prevEnd = DateTime(now.year, now.month, 0, 23, 59, 59, 999);
        return _DateRangeResult(
          start: currStart,
          end: currEnd,
          prevStart: prevStart,
          prevEnd: prevEnd,
          label: 'Bulan Ini',
        );
    }
  }
}

class _DateRangeResult {
  final DateTime? start;
  final DateTime? end;
  final DateTime? prevStart;
  final DateTime? prevEnd;
  final String label;

  const _DateRangeResult({
    this.start,
    this.end,
    this.prevStart,
    this.prevEnd,
    required this.label,
  });
}
