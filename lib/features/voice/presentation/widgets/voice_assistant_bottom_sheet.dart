import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uangmu/core/utils/currency_formatter.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/category/domain/repositories/category_repository.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';
import 'package:uangmu/features/settings/presentation/screens/settings_screen.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/transaction/domain/repositories/transaction_repository.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_bloc.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_event.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import '../../domain/models/parsed_voice_result.dart';
import '../../domain/models/voice_parsing_context.dart';
import '../bloc/voice_bloc.dart';
import '../bloc/voice_event.dart';
import '../bloc/voice_state.dart';

enum _ChatRole { user, ai, error }

class _VoiceChatMessage {
  final String id;
  final _ChatRole role;
  final String text;
  final bool isVoice;
  final bool isTyping;
  final VoiceIntent? intent;
  final List<ParsedTransactionItem> transactions;
  final bool isKeyMissing;

  const _VoiceChatMessage({
    required this.id,
    required this.role,
    required this.text,
    this.isVoice = false,
    this.isTyping = false,
    this.intent,
    this.transactions = const [],
    this.isKeyMissing = false,
  });

  _VoiceChatMessage copyWith({
    String? text,
    bool? isVoice,
    bool? isTyping,
    VoiceIntent? intent,
    List<ParsedTransactionItem>? transactions,
    bool? isKeyMissing,
  }) {
    return _VoiceChatMessage(
      id: id,
      role: role,
      text: text ?? this.text,
      isVoice: isVoice ?? this.isVoice,
      isTyping: isTyping ?? this.isTyping,
      intent: intent ?? this.intent,
      transactions: transactions ?? this.transactions,
      isKeyMissing: isKeyMissing ?? this.isKeyMissing,
    );
  }
}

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
  final _textController = TextEditingController();
  final _textFocusNode = FocusNode();
  final _scrollController = ScrollController();

  final List<_VoiceChatMessage> _messages = [];
  int _msgSeq = 0;
  bool _hasSeededWelcome = false;
  bool _awaitingAiResponse = false;

  bool _isCheckingApiKey = true;
  bool _isByokEnabled = true;
  bool _hasApiKey = false;

  bool get _isApiKeyReady => _isByokEnabled && _hasApiKey;

  @override
  void initState() {
    super.initState();
    _resetStaleBlocState();
    _loadAllCategories();
    _checkApiKeyStatus();
  }

  void _resetStaleBlocState() {
    final bloc = context.read<VoiceBloc>();
    if (bloc.state is! VoiceInitial &&
        bloc.state is! VoiceRecording &&
        bloc.state is! VoiceProcessing) {
      bloc.add(const ResetVoiceEvent());
    }
  }

  @override
  void didUpdateWidget(covariant VoiceAssistantBottomSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settingsRepository != widget.settingsRepository) {
      _checkApiKeyStatus();
    }
  }

  String _nextId() => 'msg_${_msgSeq++}';

  void _ensureWelcomeMessage() {
    if (_hasSeededWelcome || !_isApiKeyReady) return;
    _hasSeededWelcome = true;
    _messages.add(
      _VoiceChatMessage(
        id: _nextId(),
        role: _ChatRole.ai,
        text:
            'Halo! Aku asisten +UangMu. Kirim pesan suara atau ketik transaksimu di bawah—bisa catat banyak transaksi sekaligus atau tanya kondisi keuanganmu.',
      ),
    );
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
        _ensureWelcomeMessage();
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
    _textController.dispose();
    _textFocusNode.dispose();
    _scrollController.dispose();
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

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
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

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  VoiceParsingContext _buildParsingContext() {
    final wallets = context.read<WalletBloc>().state.wallets;
    return VoiceParsingContext(
      wallets: wallets,
      categories: _cachedCategories,
    );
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
    final durationLabel = _formatDuration(_recordSeconds);
    final parsingContext = _buildParsingContext();

    setState(() {
      _messages.removeWhere((m) => m.isTyping);
      _messages.add(
        _VoiceChatMessage(
          id: _nextId(),
          role: _ChatRole.user,
          text: 'Pesan suara ($durationLabel)',
          isVoice: true,
        ),
      );
      _messages.add(
        _VoiceChatMessage(
          id: _nextId(),
          role: _ChatRole.ai,
          text: '',
          isTyping: true,
        ),
      );
      _awaitingAiResponse = true;
    });
    _scrollToBottom();

    context.read<VoiceBloc>().add(StopRecordingVoiceEvent(context: parsingContext));
  }

  void _cancelRecording() {
    _stopTimer();
    context.read<VoiceBloc>().add(const CancelRecordingVoiceEvent());
  }

  void _sendTextPrompt([String? overrideText]) {
    final text = (overrideText ?? _textController.text).trim();
    if (text.isEmpty || _awaitingAiResponse) return;

    final parsingContext = _buildParsingContext();
    setState(() {
      _messages.removeWhere((m) => m.isTyping);
      _messages.add(
        _VoiceChatMessage(
          id: _nextId(),
          role: _ChatRole.user,
          text: text,
        ),
      );
      _messages.add(
        _VoiceChatMessage(
          id: _nextId(),
          role: _ChatRole.ai,
          text: '',
          isTyping: true,
        ),
      );
      _awaitingAiResponse = true;
    });
    if (overrideText == null) {
      _textController.clear();
    }
    _scrollToBottom();

    context.read<VoiceBloc>().add(
          ProcessTextVoiceEvent(
            text: text,
            context: parsingContext,
          ),
        );
  }

  void _clearChat() {
    setState(() {
      _messages.clear();
      _hasSeededWelcome = false;
      _awaitingAiResponse = false;
      _ensureWelcomeMessage();
    });
    context.read<VoiceBloc>().add(const ResetVoiceEvent());
  }

  void _handleVoiceStateChange(BuildContext context, VoiceState state) {
    if (state is VoiceProcessing && !_messages.any((m) => m.isTyping)) {
      setState(() {
        _messages.add(
          _VoiceChatMessage(
            id: _nextId(),
            role: _ChatRole.ai,
            text: '',
            isTyping: true,
          ),
        );
      });
      _scrollToBottom();
      return;
    }

    if (state is VoiceSuccess) {
      if (!_awaitingAiResponse) return;
      final result = state.result;

      setState(() {
        _awaitingAiResponse = false;
        _messages.removeWhere((m) => m.isTyping);

        // Update the latest pending voice bubble with its actual transcript when available
        if (result.rawTranscript.trim().isNotEmpty) {
          final lastUserIdx = _messages.lastIndexWhere((m) => m.role == _ChatRole.user && m.isVoice);
          if (lastUserIdx != -1) {
            _messages[lastUserIdx] = _messages[lastUserIdx].copyWith(
              text: result.rawTranscript.trim(),
            );
          }
        }

        if (result.intent == VoiceIntent.financialQuery) {
          _messages.add(
            _VoiceChatMessage(
              id: _nextId(),
              role: _ChatRole.ai,
              intent: VoiceIntent.financialQuery,
              text: result.conversationalResponse ??
                  'Tidak ada data keuangan yang ditemukan untuk pertanyaan tersebut.',
            ),
          );
        } else {
          final items = List<ParsedTransactionItem>.from(result.transactions);
          final summaryText = items.isEmpty
              ? 'Belum ada transaksi yang terdeteksi. Coba sebutkan nominal dan keterangannya, ya!'
              : 'Aku mendeteksi ${items.length} transaksi. Ketuk item jika ingin mengubah detailnya:';
          _messages.add(
            _VoiceChatMessage(
              id: _nextId(),
              role: _ChatRole.ai,
              intent: VoiceIntent.recordTransaction,
              text: summaryText,
              transactions: items,
            ),
          );
        }
      });
      _scrollToBottom();
      return;
    }

    if (state is VoiceError) {
      _stopTimer();
      setState(() {
        _awaitingAiResponse = false;
        _messages.removeWhere((m) => m.isTyping);
        _messages.add(
          _VoiceChatMessage(
            id: _nextId(),
            role: _ChatRole.error,
            text: state.message,
            isKeyMissing: state.isKeyMissing,
          ),
        );
      });
      _scrollToBottom();
    }
  }

  void _saveMessageTransactions(List<ParsedTransactionItem> transactions) {
    final defaultWalletId = context.read<WalletBloc>().state.defaultWallet?.id;
    final drafts = <TransactionDraft>[];

    for (final tx in transactions) {
      final walletId = tx.resolvedWalletId ?? defaultWalletId;
      if (walletId == null) continue;

      drafts.add(
        TransactionDraft(
          walletId: walletId,
          categoryId: tx.resolvedCategoryId,
          type: tx.type.value,
          amount: tx.amount,
          notes: tx.notes,
          transactionDate: tx.resolvedDate,
        ),
      );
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

  Future<void> _showEditTransactionModal(String messageId, int index) async {
    final msgIndex = _messages.indexWhere((m) => m.id == messageId);
    if (msgIndex == -1) return;
    final currentTransactions = _messages[msgIndex].transactions;
    if (index < 0 || index >= currentTransactions.length) return;

    final item = currentTransactions[index];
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
            final availableCategories = _cachedCategories
                .where((c) => c.type == selectedType.value)
                .toList();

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
                              color: selectedType == TransactionType.income
                                  ? const Color(0xFF047857)
                                  : Colors.black87,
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
                            final targetIdx = _messages.indexWhere((m) => m.id == messageId);
                            if (targetIdx != -1) {
                              final updatedList = List<ParsedTransactionItem>.from(
                                _messages[targetIdx].transactions,
                              );
                              updatedList[index] = item.copyWith(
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
                              _messages[targetIdx] = _messages[targetIdx].copyWith(
                                transactions: updatedList,
                              );
                            }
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

  void _removeTransactionFromMessage(String messageId, int itemIndex) {
    setState(() {
      final msgIdx = _messages.indexWhere((m) => m.id == messageId);
      if (msgIdx == -1) return;
      final updated = List<ParsedTransactionItem>.from(_messages[msgIdx].transactions)
        ..removeAt(itemIndex);
      _messages[msgIdx] = _messages[msgIdx].copyWith(transactions: updated);
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final availableHeight = (media.size.height - media.viewInsets.bottom).clamp(180.0, media.size.height);
    final chatSheetHeight = (media.size.height * 0.85).clamp(180.0, availableHeight * 0.94);

    if (_isCheckingApiKey || !_isApiKeyReady) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: availableHeight * 0.9),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDragHandle(),
                const SizedBox(height: 14),
                _buildHeader(showClearButton: false),
                const SizedBox(height: 20),
                if (_isCheckingApiKey)
                  const SizedBox(height: 160)
                else
                  _buildMissingKeyNotice(),
              ],
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: chatSheetHeight,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: BlocConsumer<VoiceBloc, VoiceState>(
          listener: _handleVoiceStateChange,
          builder: (context, state) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildDragHandle(),
                      const SizedBox(height: 12),
                      _buildHeader(showClearButton: _messages.length > 1),
                    ],
                  ),
                ),
                Divider(height: 1, color: Colors.grey.shade200),

                // Scrollable Chat Room Messages
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final maxBubbleWidth = (constraints.maxWidth - 32) * 0.82;
                      final showStarterPrompts = _messages.length <= 1 && state is! VoiceRecording;

                      return ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        itemCount: _messages.length + (showStarterPrompts ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _messages.length) {
                            return _buildStarterPrompts();
                          }
                          return _buildChatBubble(_messages[index], maxBubbleWidth);
                        },
                      );
                    },
                  ),
                ),

                // Persistent Bottom Composer (Text + Voice Recording)
                Divider(height: 1, color: Colors.grey.shade200),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  child: state is VoiceRecording
                      ? _buildRecordingComposer()
                      : _buildInputComposer(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildDragHandle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.grey.shade300,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildHeader({required bool showClearButton}) {
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  'assets/images/app_icon.png',
                  width: 30,
                  height: 30,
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
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Room Chat • Catat & tanya keuanganmu',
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
        if (showClearButton)
          IconButton(
            onPressed: _awaitingAiResponse ? null : _clearChat,
            icon: const Icon(Icons.refresh_rounded, color: Colors.grey),
            tooltip: 'Chat Baru',
          ),
        IconButton(
          onPressed: _openApiKeySettings,
          icon: const Icon(Icons.settings_outlined, color: Colors.grey),
          tooltip: 'Pengaturan Kunci AI',
        ),
      ],
    );
  }

  Widget _buildMissingKeyNotice() {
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
            decoration: const BoxDecoration(
              color: Color(0xFFFEF3C7),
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
            _isByokEnabled ? 'Gemini API Key Belum Diisi' : 'Gemini API Key Belum Diaktifkan',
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

  Widget _buildStarterPrompts() {
    const prompts = [
      'Makan siang 25rb pakai SeaBank',
      'Beli bensin 30rb dan kopi 18rb',
      'Total pengeluaran minggu ini berapa?',
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 34, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: prompts.map((prompt) {
              return ActionChip(
                onPressed: () => _sendTextPrompt(prompt),
                backgroundColor: const Color(0xFFF3F4F6),
                side: BorderSide(color: Colors.grey.shade300),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                label: Text(
                  prompt,
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Center(
            child: InkWell(
              onTap: _startRecording,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.mic_rounded, size: 18, color: Color(0xFF10B981)),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Ketuk untuk Mulai Bicara',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Color(0xFF059669),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatBubble(_VoiceChatMessage msg, double maxBubbleWidth) {
    if (msg.role == _ChatRole.user) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxBubbleWidth),
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF10B981), Color(0xFF059669)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (msg.isVoice) ...[
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.mic_rounded, size: 13, color: Colors.white70),
                    SizedBox(width: 4),
                    Text(
                      'Suara',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
              ],
              Text(
                msg.text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // AI or Error Bubble (left-aligned with compact AI avatar)
    final isError = msg.role == _ChatRole.error;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(top: 2, right: 8),
            decoration: BoxDecoration(
              color: isError ? Colors.red.shade50 : const Color(0xFF10B981),
              shape: BoxShape.circle,
              border: isError ? Border.all(color: Colors.red.shade200) : null,
            ),
            child: Icon(
              isError ? Icons.error_outline_rounded : Icons.auto_awesome_rounded,
              size: 14,
              color: isError ? Colors.red : Colors.white,
            ),
          ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(maxWidth: maxBubbleWidth),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: isError ? const Color(0xFFFEF2F2) : const Color(0xFFF3F4F6),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
                border: Border.all(
                  color: isError ? const Color(0xFFFECACA) : Colors.grey.shade200,
                ),
              ),
              child: msg.isTyping
                  ? const _TypingDotsBubble()
                  : _buildAiBubbleContent(msg),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiBubbleContent(_VoiceChatMessage msg) {
    if (msg.role == _ChatRole.error) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            msg.text,
            style: const TextStyle(
              color: Color(0xFFB91C1C),
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          if (msg.isKeyMissing) ...[
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _openApiKeySettings,
              icon: const Icon(Icons.key_rounded, size: 16),
              label: const Text('Buka Pengaturan API Key'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          msg.text,
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 13.5,
            height: 1.4,
          ),
        ),
        if (msg.intent == VoiceIntent.recordTransaction && msg.transactions.isNotEmpty) ...[
          const SizedBox(height: 10),
          ...List.generate(msg.transactions.length, (index) {
            final tx = msg.transactions[index];
            final isExp = tx.isExpense;
            final color = isExp ? Colors.red : const Color(0xFF10B981);
            final sign = isExp ? '-' : '+';

            return InkWell(
              onTap: () => _showEditTransactionModal(msg.id, index),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            isExp ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                            color: color,
                            size: 15,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tx.notes.isNotEmpty
                                ? tx.notes
                                : (isExp ? 'Pengeluaran' : 'Pemasukan'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.edit_outlined, size: 14, color: Colors.grey),
                        IconButton(
                          onPressed: () => _removeTransactionFromMessage(msg.id, index),
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 17),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          tooltip: 'Hapus item ini',
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${tx.categoryHint ?? "Lainnya"} • ${tx.walletHint ?? "Dompet Utama"}',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$sign${CurrencyFormatter.format(tx.amount)}',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: color),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _saveMessageTransactions(msg.transactions),
              icon: const Icon(Icons.check_circle_rounded, size: 18),
              label: Text(
                'Konfirmasi & Simpan (${msg.transactions.length})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildInputComposer() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _textController,
            focusNode: _textFocusNode,
            enabled: !_awaitingAiResponse,
            textInputAction: TextInputAction.send,
            decoration: InputDecoration(
              hintText: 'Ketik transaksi atau tanya AI...',
              hintStyle: const TextStyle(fontSize: 13, color: Colors.black38),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              filled: true,
              fillColor: const Color(0xFFF3F4F6),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22),
                borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.5),
              ),
            ),
            onSubmitted: (_) => _sendTextPrompt(),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          onPressed: _awaitingAiResponse ? null : _startRecording,
          icon: const Icon(Icons.mic_rounded, size: 22),
          style: IconButton.styleFrom(
            backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.12),
            foregroundColor: const Color(0xFF059669),
          ),
          tooltip: 'Rekam Suara',
        ),
        const SizedBox(width: 4),
        IconButton.filled(
          onPressed: _awaitingAiResponse ? null : () => _sendTextPrompt(),
          icon: const Icon(Icons.send_rounded, size: 18),
          style: IconButton.styleFrom(
            backgroundColor: const Color(0xFF10B981),
            foregroundColor: Colors.white,
          ),
          tooltip: 'Kirim Pesan',
        ),
      ],
    );
  }

  Widget _buildRecordingComposer() {
    final formatted = _formatDuration(_recordSeconds);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Merekam... ($formatted)',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: Colors.red,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: _cancelRecording,
            style: TextButton.styleFrom(
              foregroundColor: Colors.grey.shade700,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Batal', style: TextStyle(fontSize: 13)),
          ),
          const SizedBox(width: 6),
          ElevatedButton.icon(
            onPressed: _stopRecording,
            icon: const Icon(Icons.send_rounded, size: 15),
            label: const Text('Kirim', style: TextStyle(fontSize: 12.5)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypingDotsBubble extends StatefulWidget {
  const _TypingDotsBubble();

  @override
  State<_TypingDotsBubble> createState() => _TypingDotsBubbleState();
}

class _TypingDotsBubbleState extends State<_TypingDotsBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = (_controller.value * 3 - i) % 3;
            final active = phase >= 0 && phase < 1.2;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              margin: EdgeInsets.only(right: i < 2 ? 4 : 0),
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: active ? const Color(0xFF10B981) : Colors.grey.shade400,
                shape: BoxShape.circle,
              ),
            );
          }),
        );
      },
    );
  }
}
