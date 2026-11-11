import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uangmu/core/utils/currency_formatter.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:uangmu/features/category/domain/repositories/category_repository.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_bloc.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_event.dart';
import 'package:uangmu/features/transaction/domain/repositories/transaction_repository.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';
import 'package:uangmu/features/settings/presentation/screens/settings_screen.dart';
import '../bloc/voice_bloc.dart';
import '../bloc/voice_event.dart';
import '../bloc/voice_state.dart';
import '../../domain/models/parsed_voice_result.dart';
import '../../domain/models/voice_parsing_context.dart';

class VoiceAssistantBottomSheet extends StatefulWidget {
  final SettingsRepository settingsRepository;

  const VoiceAssistantBottomSheet({
    super.key,
    required this.settingsRepository,
  });

  @override
  State<VoiceAssistantBottomSheet> createState() => _VoiceAssistantBottomSheetState();
}

class _VoiceAssistantBottomSheetState extends State<VoiceAssistantBottomSheet> {
  Timer? _recordTimer;
  int _recordSeconds = 0;
  List<CategoryModel> _cachedCategories = [];
  final _textTestController = TextEditingController();
  bool _showTextInput = false;

  @override
  void initState() {
    super.initState();
    _loadAllCategories();
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _textTestController.dispose();
    super.dispose();
  }

  Future<void> _loadAllCategories() async {
    final catRepo = context.read<CategoryRepository>();
    final expenses = await catRepo.getCategories('expense');
    final incomes = await catRepo.getCategories('income');
    if (mounted) {
      setState(() {
        _cachedCategories = [...expenses, ...incomes];
      });
    }
  }

  void _startTimer() {
    _recordSeconds = 0;
    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() => _recordSeconds++);
      }
    });
  }

  void _stopTimer() {
    _recordTimer?.cancel();
  }

  Future<void> _startRecording() async {
    final tempDir = await getTemporaryDirectory();
    final audioPath = '${tempDir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

    if (!mounted) return;
    context.read<VoiceBloc>().add(StartRecordingVoiceEvent(tempPath: audioPath));
    _startTimer();
  }

  void _stopRecording() {
    _stopTimer();
    final wallets = context.read<WalletBloc>().state.wallets;
    final parsingContext = VoiceParsingContext(
      wallets: wallets,
      categories: _cachedCategories,
    );
    context.read<VoiceBloc>().add(StopRecordingVoiceEvent(context: parsingContext));
  }

  void _cancelRecording() {
    _stopTimer();
    context.read<VoiceBloc>().add(const CancelRecordingVoiceEvent());
  }

  void _processTextInput() {
    final text = _textTestController.text.trim();
    if (text.isEmpty) return;

    final wallets = context.read<WalletBloc>().state.wallets;
    final parsingContext = VoiceParsingContext(
      wallets: wallets,
      categories: _cachedCategories,
    );
    context.read<VoiceBloc>().add(ProcessTextVoiceEvent(
          text: text,
          context: parsingContext,
        ));
    _textTestController.clear();
  }

  void _saveAllTransactions(List<ParsedTransactionItem> transactions) {
    final defaultWalletId = context.read<WalletBloc>().state.defaultWallet?.id;
    final drafts = <TransactionDraft>[];

    for (final tx in transactions) {
      final walletId = tx.resolvedWalletId ?? defaultWalletId;
      if (walletId == null) continue;

      drafts.add(TransactionDraft(
        walletId: walletId,
        categoryId: tx.resolvedCategoryId,
        type: tx.type.value,
        amount: tx.amount,
        notes: tx.notes,
        transactionDate: tx.resolvedDate,
      ));
    }

    if (drafts.isNotEmpty) {
      context.read<TransactionBloc>().add(CreateBatchTransactionsEvent(drafts));
    }

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${drafts.length} Transaksi berhasil dicatat otomatis!'),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: BlocBuilder<VoiceBloc, VoiceState>(
        builder: (context, state) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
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
              const SizedBox(height: 18),

              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF10B981), size: 20),
                      ),
                      const SizedBox(width: 10),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'UangMu Voice AI',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.black87),
                          ),
                          Text(
                            'Bicara bebas, AI yang catat otomatis',
                            style: TextStyle(fontSize: 11, color: Colors.black54),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SettingsScreen(settingsRepository: widget.settingsRepository),
                        ),
                      );
                    },
                    icon: const Icon(Icons.settings_outlined, color: Colors.grey),
                    tooltip: 'Pengaturan Kunci AI',
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Dynamic Body based on VoiceState
              if (state is VoiceInitial) ...[
                _buildInitialView(theme),
              ] else if (state is VoiceRecording) ...[
                _buildRecordingView(theme),
              ] else if (state is VoiceProcessing) ...[
                _buildProcessingView(state.message),
              ] else if (state is VoiceError) ...[
                _buildErrorView(state),
              ] else if (state is VoiceSuccess) ...[
                _buildSuccessView(state.result, theme),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildInitialView(ThemeData theme) {
    return Column(
      children: [
        const Text(
          'Tekan tombol mikrofon lalu sebutkan transaksimu.\nBisa banyak transaksi sekaligus!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Colors.black54, height: 1.4),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded, size: 18, color: Colors.orange),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Contoh: "Makan siang 25 ribu pakai seabank dan beli bensin 30 ribu"',
                  style: TextStyle(fontSize: 12, color: Colors.black87, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Big Mic Button
        GestureDetector(
          onTap: _startRecording,
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF10B981), Color(0xFF059669)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(Icons.mic_rounded, color: Colors.white, size: 36),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Ketuk untuk Mulai Bicara',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF10B981)),
        ),
        const SizedBox(height: 12),

        // Text input toggle for testing
        TextButton.icon(
          onPressed: () => setState(() => _showTextInput = !_showTextInput),
          icon: Icon(_showTextInput ? Icons.keyboard_hide_outlined : Icons.keyboard_outlined, size: 16),
          label: Text(_showTextInput ? 'Sembunyikan Input Teks' : 'Ketik Manual / Coba Teks Prompt'),
          style: TextButton.styleFrom(foregroundColor: Colors.grey.shade600),
        ),
        if (_showTextInput) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _textTestController,
                  decoration: InputDecoration(
                    hintText: 'Ketik suara misal: beli sate 30rb gopay',
                    hintStyle: const TextStyle(fontSize: 12),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    filled: true,
                    fillColor: const Color(0xFFF3F4F6),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (_) => _processTextInput(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _processTextInput,
                icon: const Icon(Icons.send_rounded, size: 18),
                style: IconButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildRecordingView(ThemeData theme) {
    final minutes = (_recordSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_recordSeconds % 60).toString().padLeft(2, '0');

    return Column(
      children: [
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Mendengarkan... ($minutes:$seconds)',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Recording Wave / Animation placeholder
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: Colors.red.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.mic_rounded, color: Colors.white, size: 32),
            ),
          ),
        ),
        const SizedBox(height: 24),

        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: _cancelRecording,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text('Batal'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.grey.shade700,
                side: BorderSide(color: Colors.grey.shade300),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(width: 16),
            ElevatedButton.icon(
              onPressed: _stopRecording,
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text('Selesai Bicara'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProcessingView(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          const CircularProgressIndicator(color: Color(0xFF10B981)),
          const SizedBox(height: 18),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Colors.black87),
          ),
          const SizedBox(height: 4),
          const Text(
            'Mengekstrak nominal, dompet & kategori...',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView(VoiceError error) {
    return Column(
      children: [
        const Icon(Icons.error_outline_rounded, color: Colors.red, size: 44),
        const SizedBox(height: 12),
        Text(
          error.message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.red, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        if (error.isKeyMissing)
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(settingsRepository: widget.settingsRepository),
                ),
              );
            },
            icon: const Icon(Icons.key_rounded, size: 18),
            label: const Text('Buka Pengaturan API Key'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => context.read<VoiceBloc>().add(const ResetVoiceEvent()),
          child: const Text('Coba Lagi'),
        ),
      ],
    );
  }

  Widget _buildSuccessView(ParsedVoiceResult result, ThemeData theme) {
    if (result.intent == VoiceIntent.financialQuery) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: Color(0xFF10B981),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.smart_toy_rounded, color: Colors.white, size: 16),
              ),
              const SizedBox(width: 8),
              const Text(
                'Jawaban Asisten Keuangan:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              result.conversationalResponse ?? 'Tidak ada data keuangan yang ditemukan untuk pertanyaan tersebut.',
              style: const TextStyle(fontSize: 14, height: 1.4, color: Colors.black87),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => context.read<VoiceBloc>().add(const ResetVoiceEvent()),
              child: const Text('Tanya Lagi'),
            ),
          ),
        ],
      );
    }

    if (result.transactions.isEmpty) {
      return Column(
        children: [
          const Icon(Icons.search_off_rounded, size: 40, color: Colors.orange),
          const SizedBox(height: 10),
          const Text(
            'Tidak ada transaksi yang terdeteksi dari ucapan kamu.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => context.read<VoiceBloc>().add(const ResetVoiceEvent()),
            child: const Text('Bicara Ulang'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${result.transactions.length} Transaksi Terdeteksi',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            TextButton(
              onPressed: () => context.read<VoiceBloc>().add(const ResetVoiceEvent()),
              child: const Text('Bicara Lagi', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 260),
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: result.transactions.length,
            itemBuilder: (context, index) {
              final tx = result.transactions[index];
              final isExp = tx.isExpense;
              final color = isExp ? Colors.red : const Color(0xFF10B981);
              final sign = isExp ? '-' : '+';

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isExp ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                        color: color,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tx.notes.isNotEmpty ? tx.notes : (isExp ? 'Pengeluaran' : 'Pemasukan'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${tx.categoryHint ?? "Lainnya"} • ${tx.walletHint ?? "Dompet Utama"}',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$sign${CurrencyFormatter.format(tx.amount)}',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _saveAllTransactions(result.transactions),
            icon: const Icon(Icons.check_circle_rounded, size: 20),
            label: Text('Simpan Semua (${result.transactions.length}) Transaksi'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ],
    );
  }
}

