import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uangmu/core/utils/currency_formatter.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:uangmu/features/category/domain/repositories/category_repository.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_bloc.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_event.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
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
  final String initialMode; // 'voice' or 'text'

  const VoiceAssistantBottomSheet({
    super.key,
    required this.settingsRepository,
    this.initialMode = 'voice',
  });

  @override
  State<VoiceAssistantBottomSheet> createState() => _VoiceAssistantBottomSheetState();
}

class _VoiceAssistantBottomSheetState extends State<VoiceAssistantBottomSheet> {
  Timer? _recordTimer;
  int _recordSeconds = 0;
  List<CategoryModel> _cachedCategories = [];
  final _textTestController = TextEditingController();
  final _transcriptController = TextEditingController();
  final _textFocusNode = FocusNode();
  List<ParsedTransactionItem> _editableTransactions = [];
  ParsedVoiceResult? _lastLoadedResult;
  bool _isCheckingApiKey = true;
  bool _isByokEnabled = true;
  bool _hasApiKey = false;

  bool get _isApiKeyReady => _isByokEnabled && _hasApiKey;

  @override
  void initState() {
    super.initState();
    _loadAllCategories();
    _checkApiKeyStatus();
  }

  @override
  void didUpdateWidget(covariant VoiceAssistantBottomSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settingsRepository != widget.settingsRepository) {
      _checkApiKeyStatus();
    }
  }

  Future<void> _checkApiKeyStatus() async {
    final byok = await widget.settingsRepository.isByokEnabled();
    final key = await widget.settingsRepository.getGeminiApiKey();
    final hasKey = key != null && key.trim().isNotEmpty;
    if (mounted) {
      setState(() {
        _isByokEnabled = byok;
        _hasApiKey = hasKey;
        _isCheckingApiKey = false;
      });
      if (widget.initialMode == 'text' && byok && hasKey) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _textFocusNode.requestFocus();
        });
      }
    }
  }

  Future<void> _openApiKeySettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(settingsRepository: widget.settingsRepository),
      ),
    );
    await _checkApiKeyStatus();
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _textTestController.dispose();
    _transcriptController.dispose();
    _textFocusNode.dispose();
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

    if (drafts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Buat dompet terlebih dahulu untuk menyimpan transaksi.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    context.read<TransactionBloc>().add(CreateBatchTransactionsEvent(drafts));

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${drafts.length} Transaksi berhasil dicatat otomatis!'),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  void _reprocessTranscript() {
    final text = _transcriptController.text.trim();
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
  }

  Future<void> _showEditTransactionModal(int index) async {
    final item = _editableTransactions[index];
    final amountController = TextEditingController(text: item.amount.toInt().toString());
    final notesController = TextEditingController(text: item.notes);
    TransactionType selectedType = item.type;
    final wallets = context.read<WalletBloc>().state.wallets;
    String? selectedWalletId = item.resolvedWalletId ?? context.read<WalletBloc>().state.defaultWallet?.id;
    if (wallets.isNotEmpty &&
        (selectedWalletId == null || !wallets.any((w) => w.id == selectedWalletId))) {
      selectedWalletId = wallets.first.id;
    } else if (wallets.isEmpty) {
      selectedWalletId = null;
    }
    String? selectedCategoryId = item.resolvedCategoryId;
    String? modalError;

    await SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final availableCategories = _cachedCategories.where(
              (c) => c.type == selectedType.value,
            ).toList();

            if (availableCategories.isEmpty) {
              selectedCategoryId = null;
            } else if (selectedCategoryId == null ||
                !availableCategories.any((c) => c.id == selectedCategoryId)) {
              selectedCategoryId = availableCategories.first.id;
            }

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Edit Transaksi',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(modalCtx).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    if (modalError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        modalError!,
                        style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                    const SizedBox(height: 12),

                    // Tipe Transaksi
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Pengeluaran')),
                            selected: selectedType == TransactionType.expense,
                            selectedColor: Colors.red.shade100,
                            labelStyle: TextStyle(
                              color: selectedType == TransactionType.expense ? Colors.red.shade900 : Colors.black87,
                              fontWeight: FontWeight.bold,
                            ),
                            onSelected: (val) {
                              if (val) {
                                setModalState(() {
                                  selectedType = TransactionType.expense;
                                  selectedCategoryId = null;
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Pemasukan')),
                            selected: selectedType == TransactionType.income,
                            selectedColor: const Color(0xFF10B981).withValues(alpha: 0.2),
                            labelStyle: TextStyle(
                              color: selectedType == TransactionType.income ? const Color(0xFF047857) : Colors.black87,
                              fontWeight: FontWeight.bold,
                            ),
                            onSelected: (val) {
                              if (val) {
                                setModalState(() {
                                  selectedType = TransactionType.income;
                                  selectedCategoryId = null;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Nominal
                    TextField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Nominal (Rp)',
                        prefixText: 'Rp ',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Catatan / Deskripsi
                    TextField(
                      controller: notesController,
                      decoration: InputDecoration(
                        labelText: 'Deskripsi / Catatan',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Dropdown Dompet
                    DropdownButtonFormField<String>(
                      key: ValueKey('edit_wallet_${selectedWalletId ?? 'none'}'),
                      initialValue: selectedWalletId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Dompet / Akun',
                        hintText: wallets.isEmpty ? 'Belum ada dompet' : null,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: wallets.map((w) {
                        return DropdownMenuItem(
                          value: w.id,
                          child: Text(w.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: wallets.isEmpty
                          ? null
                          : (val) {
                              setModalState(() => selectedWalletId = val);
                            },
                    ),
                    const SizedBox(height: 12),

                    // Dropdown Kategori
                    DropdownButtonFormField<String>(
                      key: ValueKey('edit_cat_${selectedType.value}_${selectedCategoryId ?? 'none'}'),
                      initialValue: selectedCategoryId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Kategori',
                        hintText: availableCategories.isEmpty ? 'Lainnya' : null,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: availableCategories.map((c) {
                        return DropdownMenuItem(
                          value: c.id,
                          child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: availableCategories.isEmpty
                          ? null
                          : (val) {
                              setModalState(() => selectedCategoryId = val);
                            },
                    ),
                    const SizedBox(height: 18),

                    // Tombol Simpan Perubahan
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          final parsedAmount =
                              double.tryParse(amountController.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0.0;
                          if (parsedAmount <= 0) {
                            setModalState(() => modalError = 'Nominal harus lebih dari 0');
                            return;
                          }

                          final walletName = wallets.isEmpty
                              ? item.walletHint
                              : wallets
                                  .firstWhere(
                                    (w) => w.id == selectedWalletId,
                                    orElse: () => wallets.first,
                                  )
                                  .name;
                          final categoryName = availableCategories.isEmpty
                              ? item.categoryHint
                              : availableCategories
                                  .firstWhere(
                                    (c) => c.id == selectedCategoryId,
                                    orElse: () => availableCategories.first,
                                  )
                                  .name;

                          setState(() {
                            _editableTransactions[index] = item.copyWith(
                              type: selectedType,
                              amount: parsedAmount,
                              notes: notesController.text.trim().isNotEmpty
                                  ? notesController.text.trim()
                                  : item.notes,
                              resolvedWalletId: selectedWalletId,
                              walletHint: walletName,
                              resolvedCategoryId: selectedCategoryId,
                              categoryHint: categoryName,
                            );
                          });
                          Navigator.of(modalCtx).pop();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Simpan Perubahan'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    amountController.dispose();
    notesController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxSheetHeight = MediaQuery.of(context).size.height * 0.9;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: 24,
        ),
        child: SingleChildScrollView(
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
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.asset(
                            'assets/images/app_icon.png',
                            width: 28,
                            height: 28,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '+UangMu Voice AI',
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.black87),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Bicara bebas, AI yang catat otomatis',
                                style: TextStyle(fontSize: 11, color: Colors.black54),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _openApiKeySettings,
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
        ),
      ),
    );
  }

  Widget _buildInitialView(ThemeData theme) {
    if (_isCheckingApiKey) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFF10B981)),
        ),
      );
    }

    if (!_isApiKeyReady) {
      return Container(
        key: const ValueKey('voice_missing_key_notice'),
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFFCD34D)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.vpn_key_outlined,
                color: Color(0xFFD97706),
                size: 30,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _isByokEnabled
                  ? 'Gemini API Key Belum Diisi'
                  : 'Gemini API Key Belum Diaktifkan',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF92400E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _isByokEnabled
                  ? 'Silakan isi Gemini API Key terlebih dahulu di Pengaturan untuk menggunakan fitur Asisten AI agar tidak terjadi error.'
                  : 'Silakan aktifkan dan isi Gemini API Key di Pengaturan terlebih dahulu untuk menggunakan fitur Asisten AI.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF78350F),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const ValueKey('voice_open_settings_button'),
                onPressed: _openApiKeySettings,
                icon: const Icon(Icons.settings_rounded, size: 18),
                label: const Text(
                  'Atur API Key Sekarang',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD97706),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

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

        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.keyboard_outlined, size: 16, color: Color(0xFF10B981)),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Perintahkan melalui teks:',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textTestController,
                      focusNode: _textFocusNode,
                      decoration: InputDecoration(
                        hintText: 'Misal: Makan siang 25rb seabank dan bensin 30rb',
                        hintStyle: const TextStyle(fontSize: 12, color: Colors.black38),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.5),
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
                    tooltip: 'Kirim Teks ke AI',
                  ),
                ],
              ),
            ],
          ),
        ),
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
            Flexible(
              child: Text(
                'Mendengarkan... ($minutes:$seconds)',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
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
            Flexible(
              child: OutlinedButton.icon(
                onPressed: _cancelRecording,
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Batal', maxLines: 1, overflow: TextOverflow.ellipsis),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.grey.shade700,
                  side: BorderSide(color: Colors.grey.shade300),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: ElevatedButton.icon(
                onPressed: _stopRecording,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Selesai Bicara', maxLines: 1, overflow: TextOverflow.ellipsis),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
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
            onPressed: _openApiKeySettings,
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
    if (_lastLoadedResult != result) {
      _lastLoadedResult = result;
      _transcriptController.text = result.rawTranscript;
      _editableTransactions = List.from(result.transactions);
    }

    if (result.intent == VoiceIntent.financialQuery) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTranscriptBox(),
          const SizedBox(height: 16),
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
              const Expanded(
                child: Text(
                  'Jawaban Asisten Keuangan:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Box Speech to Text (Transkrip Ucapan)
        _buildTranscriptBox(),
        const SizedBox(height: 16),

        // 2. Header & Transaksi Terdeteksi
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '${_editableTransactions.length} Transaksi Terdeteksi',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton.icon(
              onPressed: () => context.read<VoiceBloc>().add(const ResetVoiceEvent()),
              icon: const Icon(Icons.mic_rounded, size: 16),
              label: const Text('Bicara Lagi', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (_editableTransactions.isEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Column(
              children: [
                const Icon(Icons.search_off_rounded, size: 36, color: Colors.orange),
                const SizedBox(height: 8),
                const Text(
                  'Tidak ada transaksi yang terdeteksi dari ucapan kamu.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Kamu bisa mengedit teks transkrip di atas lalu ketuk "Perbarui Transaksi", atau rekam suara ulang.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ],
            ),
          ),
        ] else ...[
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 250),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _editableTransactions.length,
              itemBuilder: (context, index) {
                final tx = _editableTransactions[index];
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
                        child: InkWell(
                          onTap: () => _showEditTransactionModal(index),
                          borderRadius: BorderRadius.circular(8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      tx.notes.isNotEmpty ? tx.notes : (isExp ? 'Pengeluaran' : 'Pemasukan'),
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.edit_outlined, size: 14, color: Colors.grey),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${tx.categoryHint ?? "Lainnya"} • ${tx.walletHint ?? "Dompet Utama"} (Ketuk untuk ubah)',
                                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$sign${CurrencyFormatter.format(tx.amount)}',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color),
                      ),
                      IconButton(
                        onPressed: () {
                          setState(() {
                            _editableTransactions.removeAt(index);
                          });
                        },
                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18),
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Hapus item ini',
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],

        const SizedBox(height: 16),

        // 3. Tombol Konfirmasi & Simpan
        if (_editableTransactions.isNotEmpty)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _saveAllTransactions(_editableTransactions),
              icon: const Icon(Icons.check_circle_rounded, size: 20),
              label: Text('Konfirmasi & Simpan (${_editableTransactions.length}) Transaksi'),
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

  Widget _buildTranscriptBox() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.record_voice_over_rounded, size: 16, color: Color(0xFF10B981)),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Transkrip Suara (Ketuk untuk edit teks):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black87),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _transcriptController,
            maxLines: null,
            style: const TextStyle(fontSize: 13, color: Colors.black87, fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              filled: true,
              fillColor: Colors.white,
              hintText: 'Teks ucapan...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _reprocessTranscript,
              icon: const Icon(Icons.auto_awesome_rounded, size: 14),
              label: const Text('Perbarui Transaksi dari Teks', style: TextStyle(fontSize: 11)),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF10B981),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

