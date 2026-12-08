import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/currency_formatter.dart';
import '../../../../../core/utils/smooth_modal.dart';
import '../../../../transaction/presentation/bloc/transaction_bloc.dart';
import '../../../../transaction/presentation/bloc/transaction_event.dart';
import '../../../../transaction/presentation/bloc/transaction_state.dart';
import '../../../../transaction/domain/models/transaction_model.dart';
import '../../../../transaction/domain/repositories/transaction_repository.dart';
import '../../../../transaction/presentation/widgets/transaction_list_item.dart';
import '../../../../category/presentation/screens/category_screen.dart';

class MiniSparklinePainter extends CustomPainter {
  final Color color;
  final List<double> values;

  MiniSparklinePainter({required this.color, required this.values});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final double stepX = size.width / (values.length - 1);
    final double minVal = values.reduce((a, b) => a < b ? a : b);
    final double maxVal = values.reduce((a, b) => a > b ? a : b);
    final double range = (maxVal - minVal) == 0 ? 1 : (maxVal - minVal);

    for (int i = 0; i < values.length; i++) {
      final x = i * stepX;
      final normalized = (values[i] - minVal) / range;
      final y = size.height - (normalized * (size.height - 8)) - 4;

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final prevX = (i - 1) * stepX;
        final prevNormalized = (values[i - 1] - minVal) / range;
        final prevY = size.height - (prevNormalized * (size.height - 8)) - 4;
        final cX = (prevX + x) / 2;
        path.cubicTo(cX, prevY, cX, y, x, y);
      }
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant MiniSparklinePainter oldDelegate) => true;
}

class StatisticsScreen extends StatefulWidget {
  final bool showAppBar;

  const StatisticsScreen({super.key, this.showAppBar = true});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  int _touchedSectionIndex = -1;
  int _displayLimit = 10;
  late DateTimeRange _dateRange;
  List<TransactionModel>? _rangeTransactions;

  final List<Color> _chartColors = [
    const Color(0xFF0991FC),
    const Color(0xFF1E293B),
    const Color(0xFF8B5CF6),
    const Color(0xFFF59E0B),
    const Color(0xFF10B981),
    const Color(0xFFEC4899),
  ];

  @override
  void initState() {
    super.initState();
    _dateRange = _currentMonthRange();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTransactionsForRange(_dateRange);
    });
  }

  Future<void> _loadTransactionsForRange(DateTimeRange range) async {
    try {
      final transactions = await context
          .read<TransactionRepository>()
          .queryTransactions(
            startDate: range.start,
            endDate: range.end,
            limit: 10000,
          );
      if (!mounted ||
          _dateRange.start != range.start ||
          _dateRange.end != range.end) {
        return;
      }
      setState(() => _rangeTransactions = transactions);
    } catch (_) {
      if (mounted) setState(() => _rangeTransactions = null);
    }
  }

  DateTimeRange _currentMonthRange() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    return DateTimeRange(start: start, end: end);
  }

  bool _inRange(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    final start = DateTime(
      _dateRange.start.year,
      _dateRange.start.month,
      _dateRange.start.day,
    );
    final end = DateTime(
      _dateRange.end.year,
      _dateRange.end.month,
      _dateRange.end.day,
    );
    return !d.isBefore(start) && !d.isAfter(end);
  }

  String _rangeLabel() {
    final fmt = DateFormat('d MMM yyyy', 'id_ID');
    final sameMonth =
        _dateRange.start.year == _dateRange.end.year &&
        _dateRange.start.month == _dateRange.end.month &&
        _dateRange.start.day == 1 &&
        _dateRange.end.day >= 28;
    final now = DateTime.now();
    if (sameMonth &&
        _dateRange.start.year == now.year &&
        _dateRange.start.month == now.month) {
      return 'Bulan Ini';
    }
    return '${fmt.format(_dateRange.start)} – ${fmt.format(_dateRange.end)}';
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _dateRange,
      locale: const Locale('id', 'ID'),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(
              context,
            ).colorScheme.copyWith(primary: AppColors.primary),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        _dateRange = DateTimeRange(
          start: picked.start,
          end: DateTime(
            picked.end.year,
            picked.end.month,
            picked.end.day,
            23,
            59,
            59,
          ),
        );
        _rangeTransactions = null;
        _displayLimit = 10;
        _touchedSectionIndex = -1;
      });
      _loadTransactionsForRange(_dateRange);
    }
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppColors.primaryDark),
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const Spacer(),
        Expanded(
          flex: 2,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  void _showCategoryPopup(
    BuildContext context, {
    required String categoryName,
    required double amount,
    required double totalExpense,
    required List<TransactionModel> expenseTransactions,
    required Color accentColor,
  }) {
    final matchingTxs = expenseTransactions
        .where((tx) => (tx.category?.name ?? 'Lain-lain') == categoryName)
        .toList();
    final percentage = totalExpense > 0
        ? ((amount / totalExpense) * 100).toStringAsFixed(1)
        : '0.0';

    SmoothModal.showSmoothDialog(
      context: context,
      builder: (dialogCtx) => Dialog(
        key: const ValueKey('statistics_category_popup'),
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      categoryName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(dialogCtx).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accentColor.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      CurrencyFormatter.format(amount),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: accentColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$percentage% dari total pengeluaran • ${matchingTxs.length} transaksi',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (matchingTxs.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Transaksi Terbaru',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                ...matchingTxs.take(4).map((tx) {
                  final title = tx.notes?.isNotEmpty == true
                      ? tx.notes!
                      : categoryName;
                  final dateStr = DateFormat(
                    'dd MMM',
                  ).format(tx.transactionDate);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${tx.wallet?.name ?? "Dompet"} • $dateStr',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          CurrencyFormatter.format(tx.amount),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.danger,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showTransactionDetail(BuildContext context, TransactionModel tx) {
    final isTransfer = tx.isTransfer;
    final isExpense = tx.isExpense;
    final color = isTransfer
        ? AppColors.primary
        : (isExpense ? AppColors.danger : AppColors.success);
    final sign = isTransfer ? '⇄ ' : (isExpense ? '-' : '+');
    String fullDateFormatted;
    try {
      fullDateFormatted = DateFormat(
        'EEEE, dd MMMM yyyy • HH:mm',
        'id_ID',
      ).format(tx.transactionDate);
    } catch (_) {
      fullDateFormatted = DateFormat(
        'dd MMM yyyy, HH:mm',
      ).format(tx.transactionDate);
    }

    SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),

              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Detail Transaksi',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(modalCtx).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Nominal Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color.withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isTransfer
                            ? 'Swap/Pindah'
                            : (isExpense ? 'Pengeluaran' : 'Pemasukan'),
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$sign${CurrencyFormatter.format(tx.amount)}',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Info Table Rows
              if (isTransfer) ...[
                _buildDetailRow(
                  icon: Icons.swap_horiz_rounded,
                  label: 'Perpindahan',
                  value:
                      '${tx.wallet?.name ?? "Dompet"} → ${tx.targetWallet?.name ?? "Tujuan"}',
                ),
              ] else ...[
                _buildDetailRow(
                  icon: Icons.category_rounded,
                  label: 'Kategori',
                  value: tx.category?.name ?? 'Lain-lain',
                ),
                const Divider(height: 20, color: AppColors.border),
                _buildDetailRow(
                  icon: Icons.account_balance_wallet_rounded,
                  label: 'Sumber Dana',
                  value: tx.wallet?.name ?? 'Dompet Utama',
                ),
              ],
              const Divider(height: 20, color: AppColors.border),
              _buildDetailRow(
                icon: Icons.calendar_today_rounded,
                label: 'Waktu Transaksi',
                value: fullDateFormatted,
              ),
              const Divider(height: 20, color: AppColors.border),
              _buildDetailRow(
                icon: Icons.edit_note_rounded,
                label: 'Catatan',
                value: tx.notes?.isNotEmpty == true
                    ? tx.notes!
                    : 'Tidak ada catatan',
              ),

              const SizedBox(height: 28),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(modalCtx).pop();
                        _confirmDeleteTransaction(context, tx);
                      },
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.danger,
                        size: 20,
                      ),
                      label: const Text(
                        'Hapus',
                        style: TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.danger),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(modalCtx).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Tutup',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _confirmDeleteTransaction(BuildContext context, TransactionModel tx) {
    SmoothModal.showSmoothDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Hapus Transaksi?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Yakin ingin menghapus transaksi "${tx.notes?.isNotEmpty == true ? tx.notes : (tx.category?.name ?? 'ini')}"? Saldo dompet akan disesuaikan kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              context.read<TransactionBloc>().add(
                DeleteTransactionEvent(tx.id),
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Transaksi berhasil dihapus'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCircleButton(BuildContext context) {
    return Material(
      color: const Color(0xFF6366F1).withValues(alpha: 0.12),
      shape: const CircleBorder(),
      child: IconButton(
        key: const ValueKey('stats_category_button'),
        onPressed: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const CategoryScreen()));
        },
        icon: const Icon(
          Icons.category_rounded,
          color: Color(0xFF6366F1),
          size: 20,
        ),
        tooltip: 'Kategori',
        constraints: const BoxConstraints.tightFor(width: 40, height: 40),
        padding: EdgeInsets.zero,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: widget.showAppBar
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              title: const Text(
                'Statistik & Analisis',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
              centerTitle: true,
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: _buildCategoryCircleButton(context),
                ),
              ],
            )
          : null,
      body: BlocConsumer<TransactionBloc, TransactionState>(
        listenWhen: (previous, current) =>
            previous.transactions != current.transactions,
        listener: (context, state) {
          _loadTransactionsForRange(_dateRange);
        },
        builder: (context, txState) {
          final allTransactions = (_rangeTransactions ?? txState.transactions)
              .where((tx) => _inRange(tx.transactionDate))
              .toList();
          final expenseTransactions = allTransactions
              .where((tx) => tx.type == 'expense')
              .toList();

          // Calculate category aggregates
          final Map<String, double> categorySums = {};
          final Map<String, int> categoryCounts = {};
          for (final tx in expenseTransactions) {
            final catName = tx.category?.name ?? 'Lain-lain';
            categorySums[catName] = (categorySums[catName] ?? 0) + tx.amount;
            categoryCounts[catName] = (categoryCounts[catName] ?? 0) + 1;
          }

          final double totalExpense = categorySums.values.fold(
            0.0,
            (a, b) => a + b,
          );

          // Top movers sorted by spending
          final sortedCategories = categorySums.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value));

          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!widget.showAppBar)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Statistik & Analisis',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 20,
                              letterSpacing: -0.3,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildCategoryCircleButton(context),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),

                // Donut Chart & Insight Card Section
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      height: 290,
                      child: PieChart(
                        PieChartData(
                          pieTouchData: PieTouchData(
                            touchCallback: (event, pieTouchResponse) {
                              if (!event.isInterestedForInteractions ||
                                  pieTouchResponse == null ||
                                  pieTouchResponse.touchedSection == null) {
                                if (event is! FlTapUpEvent) {
                                  setState(() => _touchedSectionIndex = -1);
                                }
                                return;
                              }
                              final idx = pieTouchResponse
                                  .touchedSection!
                                  .touchedSectionIndex;
                              setState(() => _touchedSectionIndex = idx);
                              if (event is FlTapUpEvent &&
                                  idx >= 0 &&
                                  idx < sortedCategories.length) {
                                final cat = sortedCategories[idx];
                                _showCategoryPopup(
                                  context,
                                  categoryName: cat.key,
                                  amount: cat.value,
                                  totalExpense: totalExpense,
                                  expenseTransactions: expenseTransactions,
                                  accentColor:
                                      _chartColors[idx % _chartColors.length],
                                );
                              }
                            },
                          ),
                          borderData: FlBorderData(show: false),
                          sectionsSpace: 4,
                          centerSpaceRadius: 75,
                          sections: sortedCategories.isEmpty
                              ? [
                                  PieChartSectionData(
                                    color: Colors.grey.shade300,
                                    value: 100,
                                    title: '',
                                    radius: 28,
                                  ),
                                ]
                              : sortedCategories.asMap().entries.map((entry) {
                                  final idx = entry.key;
                                  final item = entry.value;
                                  final isTouched = idx == _touchedSectionIndex;
                                  final double radius = isTouched ? 36.0 : 28.0;
                                  final color =
                                      _chartColors[idx % _chartColors.length];

                                  return PieChartSectionData(
                                    color: color,
                                    value: item.value,
                                    title: '',
                                    radius: radius,
                                  );
                                }).toList(),
                        ),
                      ),
                    ),

                    // Center Ring Info — tap to filter date range
                    GestureDetector(
                      onTap: _pickDateRange,
                      behavior: HitTestBehavior.opaque,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 120,
                                ),
                                child: Text(
                                  _rangeLabel(),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 12,
                                color: Colors.grey.shade500,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            CurrencyFormatter.format(totalExpense),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Floating Insight Tooltip Card
                    if (sortedCategories.isNotEmpty)
                      Builder(
                        builder: (insightCtx) {
                          final activeIdx =
                              (_touchedSectionIndex >= 0 &&
                                  _touchedSectionIndex <
                                      sortedCategories.length)
                              ? _touchedSectionIndex
                              : 0;
                          final activeCat = sortedCategories[activeIdx];
                          final activePct =
                              ((activeCat.value /
                                          (totalExpense > 0
                                              ? totalExpense
                                              : 1)) *
                                      100)
                                  .toInt();

                          return Positioned(
                            top: 4,
                            child: GestureDetector(
                              onTap: () => _showCategoryPopup(
                                context,
                                categoryName: activeCat.key,
                                amount: activeCat.value,
                                totalExpense: totalExpense,
                                expenseTransactions: expenseTransactions,
                                accentColor:
                                    _chartColors[activeIdx %
                                        _chartColors.length],
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.08,
                                      ),
                                      blurRadius: 16,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                  border: Border.all(
                                    color: AppColors.border.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryLight,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(
                                        Icons.insights_rounded,
                                        color: AppColors.primaryDark,
                                        size: 16,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Pengeluaran: ${activeCat.key}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          '$activePct% dari total pengeluaranmu',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),

                const SizedBox(height: 16),

                // TOP MOVERS Section
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Kategori teratas',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '${sortedCategories.length} Kategori',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Horizontal Top Movers Cards
                SizedBox(
                  height: 130,
                  child: sortedCategories.isEmpty
                      ? const Center(
                          child: Text(
                            'Belum ada transaksi pengeluaran bulan ini',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 13,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          scrollDirection: Axis.horizontal,
                          itemCount: sortedCategories.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final cat = sortedCategories[index];
                            final percentage =
                                ((cat.value /
                                            (totalExpense > 0
                                                ? totalExpense
                                                : 1)) *
                                        100)
                                    .toStringAsFixed(1);
                            final color =
                                _chartColors[index % _chartColors.length];

                            return GestureDetector(
                              key: ValueKey('top_mover_card_${cat.key}'),
                              onTap: () {
                                setState(() => _touchedSectionIndex = index);
                                _showCategoryPopup(
                                  context,
                                  categoryName: cat.key,
                                  amount: cat.value,
                                  totalExpense: totalExpense,
                                  expenseTransactions: expenseTransactions,
                                  accentColor: color,
                                );
                              },
                              child: Container(
                                width: 150,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: AppColors.border.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.03,
                                      ),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                cat.key,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                              Text(
                                                '${categoryCounts[cat.key] ?? 1} transaksi',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: AppColors.textMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          Icons.trending_up_rounded,
                                          size: 16,
                                          color: color,
                                        ),
                                      ],
                                    ),
                                    // Sparkline wave
                                    SizedBox(
                                      height: 24,
                                      width: double.infinity,
                                      child: CustomPaint(
                                        painter: MiniSparklinePainter(
                                          color: color,
                                          values: [10, 18, 12, 28, 22, 35, 30],
                                        ),
                                      ),
                                    ),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            CurrencyFormatter.format(cat.value),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12,
                                              color: AppColors.textPrimary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: color.withValues(
                                              alpha: 0.12,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            '$percentage%',
                                            style: TextStyle(
                                              color: color,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),

                const SizedBox(height: 24),

                // SEMUA RIWAYAT TRANSAKSI (Nempel Langsung ke Body)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Riwayat (${_rangeLabel()})',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: AppColors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox.shrink(),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                if (allTransactions.isEmpty)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    padding: const EdgeInsets.symmetric(
                      vertical: 36,
                      horizontal: 20,
                    ),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.border.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 48,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Belum Ada Transaksi',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.textSecondary,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Transaksi yang kamu catat akan muncul di sini',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        ...allTransactions.take(_displayLimit).map((tx) {
                          return TransactionListItem(
                            transaction: tx,
                            onTap: () => _showTransactionDetail(context, tx),
                            onDelete: () =>
                                _confirmDeleteTransaction(context, tx),
                          );
                        }),
                        if (allTransactions.length > _displayLimit) ...[
                          const SizedBox(height: 6),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                setState(() {
                                  _displayLimit += 10;
                                });
                              },
                              icon: const Icon(
                                Icons.expand_more_rounded,
                                size: 20,
                              ),
                              label: Text(
                                'Lihat lainnya (${allTransactions.length - _displayLimit} tersisa)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                backgroundColor: Colors.white,
                                side: BorderSide(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.5,
                                  ),
                                  width: 1.5,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
