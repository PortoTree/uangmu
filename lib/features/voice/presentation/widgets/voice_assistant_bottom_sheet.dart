import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uangmu/core/utils/currency_formatter.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/core/config/backend_config.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/category/domain/repositories/category_repository.dart';
import 'package:uangmu/features/reminder/data/services/reminder_notification_service.dart';
import 'package:uangmu/features/reminder/data/services/reminder_storage.dart';
import 'package:uangmu/features/market/domain/models/market_asset.dart';
import 'package:uangmu/features/market/domain/repositories/market_repository.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';
import 'package:uangmu/features/settings/presentation/screens/settings_screen.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/transaction/domain/repositories/transaction_repository.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_bloc.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_event.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_event.dart';
import '../../data/services/voice_chat_storage.dart';
import '../../data/services/assistant_memory_storage.dart';
import '../../domain/models/ai_persona.dart';
import '../../domain/models/parsed_voice_result.dart';
import '../../domain/models/voice_chat_message.dart';
import '../../domain/models/voice_parsing_context.dart';
import '../../domain/services/financial_snapshot_builder.dart';
import '../bloc/voice_bloc.dart';
import '../bloc/voice_event.dart';
import '../bloc/voice_state.dart';
import 'voice_visual_cards.dart';

class VoiceAssistantBottomSheet extends StatefulWidget {
  final SettingsRepository settingsRepository;
  final String initialMode; // 'voice' or 'text'
  final bool autoStartRecording;
  final VoiceChatStorage? chatStorage;

  const VoiceAssistantBottomSheet({
    super.key,
    required this.settingsRepository,
    this.initialMode = 'voice',
    this.autoStartRecording = false,
    this.chatStorage,
  });

  @override
  State<VoiceAssistantBottomSheet> createState() =>
      _VoiceAssistantBottomSheetState();
}

class _VoiceAssistantBottomSheetState extends State<VoiceAssistantBottomSheet> {
  Timer? _recordTimer;
  int _recordSeconds = 0;
  List<CategoryModel> _cachedCategories = [];
  final _textController = TextEditingController();
  final _textFocusNode = FocusNode();
  final _scrollController = ScrollController();

  final List<VoiceChatMessage> _messages = [];
  List<String> _shortcuts = List<String>.from(
    VoiceChatStorage.defaultShortcuts,
  );
  int _msgSeq = 0;
  bool _awaitingAiResponse = false;
  bool _isShortcutExpanded = false;
  bool _isDraggingShortcut = false;
  double? _shortcutDragHeight;
  bool _isFullscreen = false;
  bool _isDraggingSheet = false;
  double _sheetDragOffset = 0.0;
  bool _suppressDraftListener = false;
  bool _userEditedDraftBeforeLoad = false;

  bool _isCheckingAssistant = true;
  bool _autoConfirmEnabled = false;
  AiPersona _activePersona = AiPersona.supportiveFriend;

  final AssistantMemoryStorage _memoryStorage = const AssistantMemoryStorage();
  VoiceChatStorage get _storage =>
      widget.chatStorage ?? const VoiceChatStorage();
  bool get _isApiKeyReady => BackendConfig.isSupabaseConfigured;
  bool get _hasUserHistory => _messages.any(
    (m) =>
        m.role == VoiceChatRole.user ||
        m.role == VoiceChatRole.error ||
        (m.role == VoiceChatRole.ai &&
            (m.intent != null || m.transactions.isNotEmpty)),
  );

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onDraftTextChanged);
    _resetStaleBlocState();
    _loadAllCategories();
    _initializeChatData();
  }

  void _onDraftTextChanged() {
    if (_suppressDraftListener) return;
    _userEditedDraftBeforeLoad = true;
    _storage.saveDraft(_textController.text);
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
    if (oldWidget.settingsRepository != widget.settingsRepository ||
        oldWidget.chatStorage != widget.chatStorage) {
      _initializeChatData();
    }
  }

  String _nextId() =>
      'msg_${DateTime.now().microsecondsSinceEpoch}_${_msgSeq++}';

  VoiceChatMessage _createWelcomeMessage() {
    return VoiceChatMessage(
      id: _nextId(),
      role: VoiceChatRole.ai,
      text:
          'Halo! Aku asisten Temansly. Kirim pesan suara atau ketik transaksimu di bawah—bisa catat banyak transaksi sekaligus atau tanya kondisi keuanganmu.',
    );
  }

  Future<void> _initializeChatData() async {
    final persona = await widget.settingsRepository.getAiPersona();
    final autoConfirm = await widget.settingsRepository.isAutoConfirmEnabled();

    if (!mounted) return;
    final loadedMessages = await _storage.loadMessages();
    final loadedShortcuts = await _storage.loadShortcuts();
    final loadedDraft = await _storage.loadDraft();
    if (!mounted) return;

    final isProcessingInBg = context.read<VoiceBloc>().state is VoiceProcessing;

    if (!_userEditedDraftBeforeLoad &&
        _textController.text.isEmpty &&
        loadedDraft.isNotEmpty) {
      _suppressDraftListener = true;
      _textController.value = TextEditingValue(
        text: loadedDraft,
        selection: TextSelection.collapsed(offset: loadedDraft.length),
      );
      _suppressDraftListener = false;
    }

    setState(() {
      _activePersona = persona;
      _autoConfirmEnabled = autoConfirm;
      _isCheckingAssistant = false;
      _shortcuts = loadedShortcuts;
      if (loadedMessages.isNotEmpty && !_hasUserHistory) {
        _messages
          ..clear()
          ..addAll(loadedMessages);
      } else if (_messages.isEmpty) {
        _messages.add(_createWelcomeMessage());
      }
      if (isProcessingInBg) {
        _awaitingAiResponse = true;
        if (!_messages.any((m) => m.isTyping)) {
          _messages.add(
            VoiceChatMessage(
              id: _nextId(),
              role: VoiceChatRole.ai,
              text: '',
              isTyping: true,
            ),
          );
        }
      }
    });

    if (_autoConfirmEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final msg in List<VoiceChatMessage>.from(_messages)) {
          if (!msg.isSaved && !msg.isCancelled) {
            _maybeAutoConfirm(msg.id);
          }
        }
      });
    }

    if (widget.initialMode == 'text') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _textFocusNode.requestFocus();
      });
    } else if (widget.autoStartRecording && !isProcessingInBg) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startRecording();
      });
    }
  }

  Future<void> _openAssistantSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            SettingsScreen(settingsRepository: widget.settingsRepository),
      ),
    );
    await _initializeChatData();
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _textController.removeListener(_onDraftTextChanged);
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
      final target = _hasUserHistory
          ? 0.0
          : _scrollController.position.maxScrollExtent;
      if ((_scrollController.position.pixels - target).abs() > 1.0) {
        _scrollController.jumpTo(target);
      }
    });
  }

  Future<void> _persistMessages() async {
    await _storage.saveMessages(_messages);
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

  Future<VoiceParsingContext> _buildParsingContext() async {
    final wallets = context.read<WalletBloc>().state.wallets;

    TransactionRepository? txRepo;
    try {
      txRepo = context.read<TransactionRepository>();
    } catch (_) {
      txRepo = null;
    }
    TransactionBloc? transactionBloc;
    try {
      transactionBloc = context.read<TransactionBloc>();
    } catch (_) {
      transactionBloc = null;
    }
    final marketRepo = context.read<MarketRepository>();
    final settingsRepo = context.read<SettingsRepository>();
    CategoryRepository? categoryRepo;
    try {
      categoryRepo = context.read<CategoryRepository>();
    } catch (_) {
      categoryRepo = null;
    }

    const snapshotBuilder = FinancialSnapshotBuilder();
    final FinancialSnapshot snapshot;
    if (txRepo != null) {
      snapshot = await snapshotBuilder.buildFromRepository(
        wallets: wallets,
        transactionRepository: txRepo,
      );
    } else {
      final cachedTxs = transactionBloc?.state.transactions ?? const [];
      snapshot = snapshotBuilder.build(
        wallets: wallets,
        transactions: cachedTxs,
      );
    }

    final historyCandidates = _messages
        .where(
          (m) =>
              !m.isTyping &&
              m.role != VoiceChatRole.error &&
              m.text.trim().isNotEmpty,
        )
        .toList();
    final recentTurns =
        (historyCandidates.length > 8
                ? historyCandidates.sublist(historyCandidates.length - 8)
                : historyCandidates)
            .map(
              (m) => VoiceChatTurn(
                role: m.role == VoiceChatRole.user ? 'user' : 'ai',
                text: m.text,
              ),
            )
            .toList();

    final assistantInstruction = await settingsRepo.getAssistantInstruction();
    final assistantMemory = await _memoryStorage.loadMemory();
    List<CategoryRuleModel> categoryRules = const [];
    try {
      categoryRules = await categoryRepo?.getAllCategoryRules() ?? const [];
    } catch (_) {}
    List<MarketAsset> marketAssets = const [];
    try {
      marketAssets = await marketRepo.getAllAssets();
    } catch (_) {}

    return VoiceParsingContext(
      wallets: wallets,
      categories: _cachedCategories,
      persona: _activePersona,
      financialSnapshot: snapshot,
      recentChatHistory: recentTurns,
      recentTransactions: snapshot.recentTransactions,
      marketAssets: marketAssets,
      categoryRules: categoryRules,
      assistantInstruction: assistantInstruction,
      assistantMemory: assistantMemory,
    );
  }

  Future<void> _startRecording() async {
    final tempDir = await getTemporaryDirectory();
    final audioPath =
        '${tempDir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

    if (!mounted) return;
    context.read<VoiceBloc>().add(
      StartRecordingVoiceEvent(tempPath: audioPath),
    );
    _startTimer();
  }

  Future<void> _stopRecording() async {
    _stopTimer();
    final durationLabel = _formatDuration(_recordSeconds);
    final voiceBloc = context.read<VoiceBloc>();

    setState(() {
      _messages.removeWhere((m) => m.isTyping);
      _messages.add(
        VoiceChatMessage(
          id: _nextId(),
          role: VoiceChatRole.user,
          text: 'Pesan suara ($durationLabel)',
          isVoice: true,
        ),
      );
      _messages.add(
        VoiceChatMessage(
          id: _nextId(),
          role: VoiceChatRole.ai,
          text: '',
          isTyping: true,
        ),
      );
      _awaitingAiResponse = true;
      _isShortcutExpanded = false;
      _isDraggingShortcut = false;
      _shortcutDragHeight = null;
    });
    _persistMessages();
    _scrollToBottom();

    final parsingContext = await _buildParsingContext();
    voiceBloc.add(StopRecordingVoiceEvent(context: parsingContext));
  }

  void _cancelRecording() {
    _stopTimer();
    context.read<VoiceBloc>().add(const CancelRecordingVoiceEvent());
  }

  Future<void> _sendTextPrompt([String? overrideText]) async {
    final text = (overrideText ?? _textController.text).trim();
    if (text.isEmpty || _awaitingAiResponse) return;
    final voiceBloc = context.read<VoiceBloc>();

    setState(() {
      _messages.removeWhere((m) => m.isTyping);
      _messages.add(
        VoiceChatMessage(id: _nextId(), role: VoiceChatRole.user, text: text),
      );
      _messages.add(
        VoiceChatMessage(
          id: _nextId(),
          role: VoiceChatRole.ai,
          text: '',
          isTyping: true,
        ),
      );
      _awaitingAiResponse = true;
      _isShortcutExpanded = false;
      _isDraggingShortcut = false;
      _shortcutDragHeight = null;
    });
    final parsingContextFuture = _buildParsingContext();
    if (overrideText == null) {
      _suppressDraftListener = true;
      _textController.clear();
      _suppressDraftListener = false;
      await _storage.clearDraft();
    }
    _persistMessages();
    _scrollToBottom();

    final parsingContext = await parsingContextFuture;
    voiceBloc.add(ProcessTextVoiceEvent(text: text, context: parsingContext));
  }

  Future<void> _confirmAndClearChat() async {
    if (_awaitingAiResponse) return;

    final confirmed = await SmoothModal.showSmoothDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Hapus Riwayat Chat?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: const Text(
          'Seluruh riwayat obrolan AI saat ini akan dihapus dan obrolan dimulai dari awal.',
          style: TextStyle(fontSize: 13.5, color: Colors.black87, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            key: const ValueKey('voice_confirm_reset_button'),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Ya, Reset'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _clearChat();
    }
  }

  Future<void> _clearChat() async {
    await _storage.clearMessages();
    if (!mounted) return;
    setState(() {
      _messages
        ..clear()
        ..add(_createWelcomeMessage());
      _awaitingAiResponse = false;
    });
    context.read<VoiceBloc>().add(const ResetVoiceEvent());
  }

  Future<void> _showShortcutDialog({int? editIndex}) async {
    final isEdit = editIndex != null;
    if (isEdit && (editIndex < 0 || editIndex >= _shortcuts.length)) return;
    if (!isEdit && _shortcuts.length >= VoiceChatStorage.maxShortcuts) return;

    await SmoothModal.showSmoothDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return _ShortcutDialogContent(
          initialText: isEdit ? _shortcuts[editIndex] : '',
          isEdit: isEdit,
          onDelete: !isEdit
              ? null
              : () async {
                  final updated = List<String>.from(_shortcuts)
                    ..removeAt(editIndex);
                  await _storage.saveShortcuts(updated);
                  if (mounted) {
                    setState(() => _shortcuts = updated);
                  }
                  if (dialogCtx.mounted) {
                    Navigator.of(dialogCtx).pop();
                  }
                },
          onSave: (value) async {
            final updated = List<String>.from(_shortcuts);
            if (isEdit) {
              updated[editIndex] = value;
            } else if (updated.length < VoiceChatStorage.maxShortcuts) {
              updated.add(value);
            }

            await _storage.saveShortcuts(updated);
            if (mounted) {
              setState(() => _shortcuts = updated);
            }
            if (dialogCtx.mounted) {
              Navigator.of(dialogCtx).pop();
            }
          },
        );
      },
    );
  }

  void _handleVoiceStateChange(BuildContext context, VoiceState state) {
    if (state is VoiceProcessing && !_messages.any((m) => m.isTyping)) {
      setState(() {
        _messages.add(
          VoiceChatMessage(
            id: _nextId(),
            role: VoiceChatRole.ai,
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
          final lastUserIdx = _messages.lastIndexWhere(
            (m) => m.role == VoiceChatRole.user && m.isVoice,
          );
          if (lastUserIdx != -1) {
            _messages[lastUserIdx] = _messages[lastUserIdx].copyWith(
              text: result.rawTranscript.trim(),
            );
          }
        }

        _messages.add(
          VoiceChatMessage.fromParsedVoiceResult(result, id: _nextId()),
        );
      });
      _persistMessages();
      unawaited(
        _memoryStorage
            .rememberTurn(
              userText: result.rawTranscript,
              assistantText: result.conversationalResponse ?? '',
            )
            .catchError((_) {}),
      );
      _scrollToBottom();
      final newMsgId = _messages.isNotEmpty ? _messages.last.id : null;
      if (newMsgId != null) {
        _maybeAutoConfirm(newMsgId);
      }
      return;
    }

    if (state is VoiceError) {
      _stopTimer();
      final errorMessage = VoiceChatMessage(
        id: _nextId(),
        role: state.isDailyPromptLimit ? VoiceChatRole.ai : VoiceChatRole.error,
        text: state.message,
        isKeyMissing: state.isKeyMissing,
      );
      setState(() {
        _awaitingAiResponse = false;
        _messages.removeWhere((m) => m.isTyping);
        _messages.add(errorMessage);
      });
      _persistMessages();
      _scrollToBottom();
    }
  }

  Future<void> _maybeAutoConfirm(String messageId) async {
    if (!_autoConfirmEnabled || !mounted) return;
    final msg = _messages.where((m) => m.id == messageId).firstOrNull;
    if (msg == null || msg.isSaved || msg.isCancelled) return;

    switch (msg.intent) {
      case VoiceIntent.recordTransaction:
        if (msg.transactions.isNotEmpty) {
          await _saveMessageTransactions(messageId);
        }
        break;
      case VoiceIntent.transferWallet:
        await _confirmTransfer(messageId);
        break;
      case VoiceIntent.editTransaction:
      case VoiceIntent.deleteTransaction:
        await _confirmMutation(messageId);
        break;
      case VoiceIntent.createReminder:
      case VoiceIntent.editReminder:
      case VoiceIntent.deleteReminder:
        await _confirmReminder(messageId);
        break;
      case VoiceIntent.manageCategory:
        await _confirmCategoryAction(messageId);
        break;
      case VoiceIntent.createWallet:
      case VoiceIntent.editWallet:
      case VoiceIntent.deleteWallet:
        await _confirmWalletAction(messageId);
        break;
      default:
        break;
    }
  }

  Future<void> _confirmCategoryAction(String messageId) async {
    final msgIndex = _messages.indexWhere((m) => m.id == messageId);
    if (msgIndex == -1) return;
    final msg = _messages[msgIndex];
    final action = msg.categoryAction;
    if (action == null || msg.isSaved || msg.isCancelled) return;

    final repo = context.read<CategoryRepository>();
    try {
      if (action.target == 'category') {
        if (action.action == 'create') {
          await repo.createCustomCategory(
            name: action.name ?? action.categoryHint ?? action.label ?? '',
            type: action.type,
          );
        } else if (action.action == 'edit' &&
            action.resolvedCategoryId != null) {
          await repo.updateCategory(
            categoryId: action.resolvedCategoryId!,
            name: action.name ?? action.label ?? action.categoryHint ?? '',
          );
        } else if (action.action == 'delete' &&
            action.resolvedCategoryId != null) {
          await repo.deleteCategory(action.resolvedCategoryId!);
        }
      } else {
        if (action.action == 'create') {
          var categoryId = action.resolvedCategoryId;
          if (categoryId == null &&
              (action.categoryHint ?? '').trim().isNotEmpty) {
            final category = await repo.findCategoryByKeyword(
              action.categoryHint!,
              action.type,
            );
            if (category != null) categoryId = category.id;
            categoryId ??= (await repo.createCustomCategory(
              name: action.categoryHint!,
              type: action.type,
            )).id;
          }
          if (categoryId != null) {
            await repo.createCategoryRule(
              parentCategoryId: categoryId,
              label: action.label ?? action.ruleHint ?? '',
              nominal: action.nominal,
              period: action.period,
              type: action.type,
            );
          }
        } else if (action.action == 'edit' && action.resolvedRuleId != null) {
          await repo.updateCategoryRule(
            ruleId: action.resolvedRuleId!,
            label: action.label ?? action.ruleHint ?? '',
            nominal: action.nominal,
            period: action.period,
          );
        } else if (action.action == 'delete' && action.resolvedRuleId != null) {
          await repo.deleteCategoryRule(action.resolvedRuleId!);
        }
      }

      setState(() {
        _messages[msgIndex] = msg.copyWith(isSaved: true);
      });
      await _persistMessages();
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Kategori berhasil diperbarui.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Kategori gagal diperbarui.')),
        );
      }
    }
  }

  Future<void> _confirmWalletAction(String messageId) async {
    final msgIndex = _messages.indexWhere((m) => m.id == messageId);
    if (msgIndex == -1) return;
    final msg = _messages[msgIndex];
    final action = msg.walletAction;
    if (action == null || msg.isSaved || msg.isCancelled) return;

    final walletBloc = context.read<WalletBloc>();
    switch (action.action) {
      case 'create':
        final name = (action.name ?? action.walletHint ?? '').trim();
        if (name.isEmpty) return;
        walletBloc.add(
          CreateWalletEvent(
            name: name,
            type: action.type ?? 'cash',
            initialBalance: action.balance ?? 0,
          ),
        );
        break;
      case 'edit':
        final walletId = action.resolvedWalletId;
        if (walletId == null) return;
        final existing = walletBloc.state.wallets
            .where((w) => w.id == walletId)
            .firstOrNull;
        if (existing == null) return;
        walletBloc.add(
          UpdateWalletEvent(
            walletId: walletId,
            name: (action.name ?? existing.name).trim(),
            type: action.type ?? existing.type,
            balance: action.balance ?? existing.balance,
            targetAmount: existing.targetAmount,
          ),
        );
        break;
      case 'delete':
        final walletId = action.resolvedWalletId;
        if (walletId == null) return;
        walletBloc.add(DeleteWalletEvent(walletId));
        break;
      default:
        return;
    }

    setState(() {
      _messages[msgIndex] = msg.copyWith(isSaved: true);
    });
    await _persistMessages();
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('Aksi dompet berhasil diterapkan.'),
        backgroundColor: Color(0xFF10B981),
      ),
    );
  }

  Future<void> _saveMessageTransactions(String messageId) async {
    final msgIndex = _messages.indexWhere((m) => m.id == messageId);
    if (msgIndex == -1) return;
    final msg = _messages[msgIndex];
    if (msg.isSaved) return;

    final defaultWalletId = context.read<WalletBloc>().state.defaultWallet?.id;
    final drafts = <TransactionDraft>[];

    for (final tx in msg.transactions) {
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
          content: Text(
            'Buat dompet terlebih dahulu untuk menyimpan transaksi.',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    context.read<TransactionBloc>().add(CreateBatchTransactionsEvent(drafts));

    setState(() {
      _messages[msgIndex] = msg.copyWith(isSaved: true);
    });
    await _persistMessages();

    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          '${drafts.length} Transaksi berhasil dicatat! Lanjutkan ngobrol yuk.',
        ),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  Future<void> _confirmTransfer(String messageId) async {
    final msgIndex = _messages.indexWhere((m) => m.id == messageId);
    if (msgIndex == -1) return;
    final msg = _messages[msgIndex];
    final transfer = msg.transfer;
    if (transfer == null || msg.isSaved || msg.isCancelled) return;

    final sourceId = transfer.resolvedSourceWalletId;
    final targetId = transfer.resolvedTargetWalletId;
    if (sourceId == null ||
        targetId == null ||
        sourceId == targetId ||
        transfer.amount <= 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text(
            'Pastikan dompet asal dan tujuan berbeda serta nominal > 0.',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    context.read<TransactionBloc>().add(
      CreateTransferEvent(
        sourceWalletId: sourceId,
        targetWalletId: targetId,
        amount: transfer.amount,
        notes: transfer.notes,
        transactionDate: transfer.resolvedDate,
      ),
    );

    setState(() {
      _messages[msgIndex] = msg.copyWith(isSaved: true);
    });
    await _persistMessages();
  }

  Future<void> _confirmMutation(String messageId) async {
    final msgIndex = _messages.indexWhere((m) => m.id == messageId);
    if (msgIndex == -1) return;
    final msg = _messages[msgIndex];
    final mutation = msg.mutation;
    if (mutation == null ||
        msg.isSaved ||
        msg.isCancelled ||
        mutation.targetTransactionId == null ||
        mutation.targetTransactionId!.isEmpty) {
      return;
    }

    final txBloc = context.read<TransactionBloc>();
    if (mutation.isDelete) {
      txBloc.add(DeleteTransactionEvent(mutation.targetTransactionId!));
    } else {
      final walletId =
          mutation.resolvedWalletId ??
          mutation.originalWalletId ??
          context.read<WalletBloc>().state.defaultWallet?.id;
      final effectiveAmount = mutation.newAmount ?? mutation.originalAmount;
      if (walletId == null || effectiveAmount == null || effectiveAmount <= 0)
        return;

      txBloc.add(
        UpdateTransactionEvent(
          transactionId: mutation.targetTransactionId!,
          walletId: walletId,
          targetWalletId: mutation.originalTargetWalletId,
          categoryId:
              mutation.resolvedCategoryId ?? mutation.originalCategoryId,
          type: (mutation.targetType ?? TransactionType.expense).value,
          amount: effectiveAmount,
          notes: mutation.newNotes ?? mutation.originalNotes,
          transactionDate:
              mutation.newDate ?? mutation.originalDate ?? DateTime.now(),
        ),
      );
    }

    setState(() {
      _messages[msgIndex] = msg.copyWith(isSaved: true);
    });
    await _persistMessages();
  }

  Future<void> _confirmReminder(String messageId) async {
    final msgIndex = _messages.indexWhere((m) => m.id == messageId);
    if (msgIndex == -1) return;
    final msg = _messages[msgIndex];
    final draft = msg.reminder;
    if (draft == null || msg.isSaved || msg.isCancelled) return;

    final type = switch (draft.reminderType) {
      'spending_limit' => ReminderType.spendingLimit,
      'low_balance' => ReminderType.lowBalance,
      _ => ReminderType.scheduledBill,
    };
    final freq = switch (draft.frequency) {
      'daily' => ReminderFrequency.daily,
      'weekly' => ReminderFrequency.weekly,
      _ => ReminderFrequency.monthly,
    };

    const reminderStorage = ReminderStorage();
    const notifService = ReminderNotificationService();
    final existing = await reminderStorage.loadReminders();
    final settings = await reminderStorage.loadSettings();

    final newItem = ReminderItem(
      id: 'rem_ai_${DateTime.now().microsecondsSinceEpoch}',
      title: draft.title,
      amount: draft.amount,
      frequency: freq,
      scheduledAt: draft.resolvedScheduledAt,
      type: type,
      categoryId: draft.resolvedCategoryId,
      categoryName: draft.resolvedCategoryName ?? draft.categoryHint,
      walletId: draft.resolvedWalletId,
      walletName: draft.resolvedWalletName ?? draft.walletHint,
    );

    final titleKey = draft.title.trim().toLowerCase();
    if (msg.intent == VoiceIntent.deleteReminder) {
      final remaining = existing.where((item) {
        final sameTitle =
            titleKey.isNotEmpty && item.title.toLowerCase().contains(titleKey);
        return !sameTitle;
      }).toList();
      await reminderStorage.saveReminders(remaining);
    } else if (msg.intent == VoiceIntent.editReminder) {
      var updated = false;
      final remaining = existing.map((item) {
        final sameTitle =
            titleKey.isNotEmpty && item.title.toLowerCase().contains(titleKey);
        if (!sameTitle || updated) return item;
        updated = true;
        return item.copyWith(
          title: draft.title,
          amount: draft.amount,
          frequency: freq,
          scheduledAt: draft.resolvedScheduledAt,
          type: type,
          categoryId: draft.resolvedCategoryId,
          categoryName: draft.resolvedCategoryName ?? draft.categoryHint,
          walletId: draft.resolvedWalletId,
          walletName: draft.resolvedWalletName ?? draft.walletHint,
          isEnabled: true,
        );
      }).toList();
      await reminderStorage.saveReminders(
        updated ? remaining : [...remaining, newItem],
      );
    } else {
      await reminderStorage.saveReminders([...existing, newItem]);
    }

    if (type == ReminderType.scheduledBill &&
        msg.intent != VoiceIntent.deleteReminder) {
      await notifService.scheduleReminder(newItem, settings);
    } else if (mounted) {
      final wallets = context.read<WalletBloc>().state.wallets;
      final txs = context.read<TransactionBloc>().state.transactions;
      List<CategoryRuleModel> categoryRules = const [];
      try {
        categoryRules = await context
            .read<CategoryRepository>()
            .getAllCategoryRules();
      } catch (_) {}
      await notifService.evaluateAndNotify(
        wallets: wallets,
        transactions: txs,
        categoryRules: categoryRules,
      );
    }

    if (!mounted) return;
    setState(() {
      _messages[msgIndex] = msg.copyWith(isSaved: true);
    });
    await _persistMessages();
  }

  Future<void> _cancelAction(String messageId) async {
    final msgIndex = _messages.indexWhere((m) => m.id == messageId);
    if (msgIndex == -1) return;
    setState(() {
      _messages[msgIndex] = _messages[msgIndex].copyWith(isCancelled: true);
    });
    await _persistMessages();
  }

  Future<void> _showEditTransactionModal(String messageId, int index) async {
    final msgIndex = _messages.indexWhere((m) => m.id == messageId);
    if (msgIndex == -1) return;
    final targetMsg = _messages[msgIndex];
    if (targetMsg.isSaved) return;
    final currentTransactions = targetMsg.transactions;
    if (index < 0 || index >= currentTransactions.length) return;

    final item = currentTransactions[index];
    final amountController = TextEditingController(
      text: item.amount.toInt().toString(),
    );
    final notesController = TextEditingController(text: item.notes);
    TransactionType selectedType = item.type;
    final wallets = context.read<WalletBloc>().state.wallets;
    String? selectedWalletId =
        item.resolvedWalletId ??
        context.read<WalletBloc>().state.defaultWallet?.id;
    if (wallets.isNotEmpty &&
        (selectedWalletId == null ||
            !wallets.any((w) => w.id == selectedWalletId))) {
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
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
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
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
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
                              color: selectedType == TransactionType.expense
                                  ? Colors.red.shade900
                                  : Colors.black87,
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
                            selectedColor: const Color(
                              0xFF10B981,
                            ).withValues(alpha: 0.2),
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
                      inputFormatters: [ThousandSeparatorInputFormatter()],
                      decoration: InputDecoration(
                        labelText: 'Nominal',
                        prefixText: 'Rp ',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Catatan / Deskripsi
                    TextField(
                      controller: notesController,
                      decoration: InputDecoration(
                        labelText: 'Deskripsi / Catatan',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Dropdown Dompet
                    DropdownButtonFormField<String>(
                      key: ValueKey(
                        'edit_wallet_${selectedWalletId ?? 'none'}',
                      ),
                      initialValue: selectedWalletId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Dompet / Akun',
                        hintText: wallets.isEmpty ? 'Belum ada dompet' : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: wallets.map((w) {
                        return DropdownMenuItem(
                          value: w.id,
                          child: Text(
                            w.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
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
                      key: ValueKey(
                        'edit_cat_${selectedType.value}_${selectedCategoryId ?? 'none'}',
                      ),
                      initialValue: selectedCategoryId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Kategori',
                        hintText: availableCategories.isEmpty
                            ? 'Lainnya'
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: availableCategories.map((c) {
                        return DropdownMenuItem(
                          value: c.id,
                          child: Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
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
                              double.tryParse(
                                amountController.text.replaceAll(
                                  RegExp(r'[^0-9]'),
                                  '',
                                ),
                              ) ??
                              0.0;
                          if (parsedAmount <= 0) {
                            setModalState(
                              () => modalError = 'Nominal harus lebih dari 0',
                            );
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
                            final targetIdx = _messages.indexWhere(
                              (m) => m.id == messageId,
                            );
                            if (targetIdx != -1) {
                              final updatedList =
                                  List<ParsedTransactionItem>.from(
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
                              _messages[targetIdx] = _messages[targetIdx]
                                  .copyWith(transactions: updatedList);
                            }
                          });
                          _persistMessages();
                          Navigator.of(modalCtx).pop();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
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
      if (msgIdx == -1 || _messages[msgIdx].isSaved) return;
      final updated = List<ParsedTransactionItem>.from(
        _messages[msgIdx].transactions,
      )..removeAt(itemIndex);
      _messages[msgIdx] = _messages[msgIdx].copyWith(transactions: updated);
    });
    _persistMessages();
  }

  void _onSheetVerticalDragStart(DragStartDetails details) {
    setState(() {
      _isDraggingSheet = true;
      _sheetDragOffset = 0.0;
    });
  }

  void _onSheetVerticalDragUpdate(DragUpdateDetails details) {
    setState(() {
      _sheetDragOffset = (_sheetDragOffset + details.delta.dy).clamp(
        _isFullscreen ? 0.0 : -220.0,
        280.0,
      );
    });
  }

  void _onSheetVerticalDragEnd(DragEndDetails details) {
    final velocityY = details.velocity.pixelsPerSecond.dy;
    if (_isFullscreen) {
      final shouldExitFullscreen = _sheetDragOffset > 55 || velocityY > 320;
      setState(() {
        _isDraggingSheet = false;
        _sheetDragOffset = 0.0;
        if (shouldExitFullscreen) {
          _isFullscreen = false;
        }
      });
      return;
    }

    if (_sheetDragOffset < -45 || velocityY < -320) {
      setState(() {
        _isDraggingSheet = false;
        _sheetDragOffset = 0.0;
        _isFullscreen = true;
      });
      return;
    }

    if (_sheetDragOffset > 90 || velocityY > 420) {
      setState(() {
        _isDraggingSheet = false;
        _sheetDragOffset = 0.0;
      });
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return;
    }

    setState(() {
      _isDraggingSheet = false;
      _sheetDragOffset = 0.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboardOpen = media.viewInsets.bottom > 0;
    final availableHeight = (media.size.height - media.viewInsets.bottom).clamp(
      180.0,
      media.size.height,
    );
    final normalHeight = (media.size.height * 0.85).clamp(
      180.0,
      availableHeight * 0.94,
    );
    final fullscreenHeight = availableHeight;
    final interactiveHeight = _isFullscreen
        ? (fullscreenHeight -
                  _sheetDragOffset.clamp(0.0, fullscreenHeight - normalHeight))
              .clamp(normalHeight, fullscreenHeight)
        : (normalHeight +
                  (-_sheetDragOffset).clamp(
                    0.0,
                    fullscreenHeight - normalHeight,
                  ))
              .clamp(normalHeight, fullscreenHeight);
    final dismissTranslateY = (!_isFullscreen && _sheetDragOffset > 0)
        ? _sheetDragOffset
        : 0.0;
    final effectiveTopRadius = (_isFullscreen && _sheetDragOffset <= 12)
        ? 0.0
        : 28.0;
    final effectiveTopPadding = _isFullscreen && !keyboardOpen
        ? (media.padding.top + 8.0)
        : 14.0;

    if (_isCheckingAssistant || !_isApiKeyReady) {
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
                if (_isCheckingAssistant)
                  const SizedBox(height: 160)
                else
                  _buildMissingKeyNotice(),
              ],
            ),
          ),
        ),
      );
    }

    return Transform.translate(
      offset: Offset(0, dismissTranslateY),
      child: AnimatedContainer(
        duration: _isDraggingSheet
            ? Duration.zero
            : const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        height: interactiveHeight,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(effectiveTopRadius),
          ),
        ),
        child: BlocConsumer<VoiceBloc, VoiceState>(
          listener: _handleVoiceStateChange,
          builder: (context, state) {
            final showVoiceActionPill =
                !_hasUserHistory && state is! VoiceRecording;

            return Column(
              children: [
                GestureDetector(
                  key: const ValueKey('voice_header_drag_area'),
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: _onSheetVerticalDragStart,
                  onVerticalDragUpdate: _onSheetVerticalDragUpdate,
                  onVerticalDragEnd: _onSheetVerticalDragEnd,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      effectiveTopPadding,
                      12,
                      10,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildDragHandle(),
                        const SizedBox(height: 12),
                        _buildHeader(showClearButton: _hasUserHistory),
                      ],
                    ),
                  ),
                ),
                Divider(height: 1, color: Colors.grey.shade200),

                // Scrollable Chat Room Messages + Floating Expand-Up Shortcut Layer
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final maxBubbleWidth = (constraints.maxWidth - 32) * 0.82;
                      final maxShortcutBodyHeight =
                          (constraints.maxHeight * 0.62).clamp(110.0, 270.0);
                      final showShortcutOverlay = state is! VoiceRecording;

                      return Stack(
                        children: [
                          Positioned.fill(
                            child: _hasUserHistory
                                ? ListView.builder(
                                    controller: _scrollController,
                                    reverse: true,
                                    padding: EdgeInsets.fromLTRB(
                                      16,
                                      14,
                                      16,
                                      showShortcutOverlay ? 40 : 14,
                                    ),
                                    itemCount: _messages.length,
                                    itemBuilder: (context, index) {
                                      final msg =
                                          _messages[_messages.length -
                                              1 -
                                              index];
                                      return _buildChatBubble(
                                        msg,
                                        maxBubbleWidth,
                                      );
                                    },
                                  )
                                : ListView.builder(
                                    controller: _scrollController,
                                    padding: EdgeInsets.fromLTRB(
                                      16,
                                      14,
                                      16,
                                      showShortcutOverlay ? 40 : 14,
                                    ),
                                    itemCount:
                                        _messages.length +
                                        (showVoiceActionPill ? 1 : 0),
                                    itemBuilder: (context, index) {
                                      if (index == _messages.length) {
                                        return _buildEmptyChatVoicePill();
                                      }
                                      return _buildChatBubble(
                                        _messages[index],
                                        maxBubbleWidth,
                                      );
                                    },
                                  ),
                          ),
                          if (showShortcutOverlay &&
                              _isShortcutExpanded &&
                              !_isDraggingShortcut)
                            Positioned.fill(
                              child: GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onTap: () {
                                  setState(() {
                                    _isShortcutExpanded = false;
                                    _shortcutDragHeight = null;
                                  });
                                },
                              ),
                            ),
                          if (showShortcutOverlay)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: _buildExpandableShortcutOverlay(
                                maxShortcutBodyHeight,
                              ),
                            ),
                        ],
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'AI Asisten Temansly',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    PopupMenuButton<AiPersona>(
                      key: const ValueKey('voice_persona_pill'),
                      padding: EdgeInsets.zero,
                      initialValue: _activePersona,
                      onSelected: (next) async {
                        setState(() => _activePersona = next);
                        await widget.settingsRepository.setAiPersona(next);
                      },
                      itemBuilder: (ctx) => AiPersona.values.map((p) {
                        return PopupMenuItem<AiPersona>(
                          value: p,
                          child: Row(
                            children: [
                              Icon(
                                p == _activePersona
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 16,
                                color: p == _activePersona
                                    ? const Color(0xFF10B981)
                                    : Colors.grey,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  p.label,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              size: 11.5,
                              color: Color(0xFF059669),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _activePersona.shortLabel,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.expand_more_rounded,
                              size: 14,
                              color: Colors.grey.shade600,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showClearButton)
          IconButton(
            key: const ValueKey('voice_refresh_chat_button'),
            onPressed: _awaitingAiResponse ? null : _confirmAndClearChat,
            icon: const Icon(Icons.refresh_rounded, color: Colors.grey),
            tooltip: 'Reset Chat',
          ),
        IconButton(
          key: const ValueKey('voice_fullscreen_toggle_button'),
          onPressed: () {
            setState(() {
              _isFullscreen = !_isFullscreen;
              _sheetDragOffset = 0.0;
            });
          },
          icon: Icon(
            _isFullscreen
                ? Icons.fullscreen_exit_rounded
                : Icons.fullscreen_rounded,
            color: Colors.grey.shade700,
          ),
          tooltip: _isFullscreen ? 'Keluar Fullscreen' : 'Layar Penuh',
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
          const Text(
            'Layanan Asisten Belum Tersedia',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF92400E),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Gateway Temansly belum dikonfigurasi untuk build ini. Fitur keuangan lokal tetap tersedia.',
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
              onPressed: _openAssistantSettings,
              icon: const Icon(Icons.settings_rounded, size: 18),
              label: const Text(
                'Buka Pengaturan',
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

  /// Green pill voice trigger shown in the user (right-aligned) chat area
  /// ONLY while chat history has no user messages yet.
  Widget _buildEmptyChatVoicePill() {
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey('voice_empty_chat_pill'),
            onTap: _startRecording,
            borderRadius: BorderRadius.circular(24),
            child: Ink(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF10B981), Color(0xFF059669)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF10B981).withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.mic_rounded, size: 18, color: Colors.white),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Ketuk untuk Mulai Bicara',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Colors.white,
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
      ),
    );
  }

  Widget _buildExpandableShortcutOverlay(double maxBodyHeight) {
    final targetBodyHeight =
        (_shortcutDragHeight ?? (_isShortcutExpanded ? maxBodyHeight : 0.0))
            .clamp(0.0, maxBodyHeight);
    final isOpen = targetBodyHeight > 2;
    final canAddMore = _shortcuts.length < VoiceChatStorage.maxShortcuts;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isOpen ? 0.08 : 0.03),
            blurRadius: isOpen ? 14 : 6,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            key: const ValueKey('voice_shortcut_handle'),
            behavior: HitTestBehavior.opaque,
            onTap: _awaitingAiResponse
                ? null
                : () {
                    setState(() {
                      _isShortcutExpanded = !_isShortcutExpanded;
                      _isDraggingShortcut = false;
                      _shortcutDragHeight = null;
                    });
                  },
            onVerticalDragStart: _awaitingAiResponse
                ? null
                : (_) {
                    setState(() {
                      _isDraggingShortcut = true;
                      _shortcutDragHeight = _isShortcutExpanded
                          ? maxBodyHeight
                          : 0.0;
                    });
                  },
            onVerticalDragUpdate: _awaitingAiResponse
                ? null
                : (details) {
                    setState(() {
                      final next =
                          (_shortcutDragHeight ?? 0.0) - details.delta.dy;
                      _shortcutDragHeight = next.clamp(0.0, maxBodyHeight);
                    });
                  },
            onVerticalDragEnd: _awaitingAiResponse
                ? null
                : (details) {
                    final height = _shortcutDragHeight ?? 0.0;
                    final velocity = details.primaryVelocity ?? 0.0;
                    final shouldExpand =
                        velocity < -220 ||
                        (velocity <= 220 && height > maxBodyHeight * 0.38);
                    setState(() {
                      _isDraggingShortcut = false;
                      _isShortcutExpanded = shouldExpand;
                      _shortcutDragHeight = null;
                    });
                  },
            child: SizedBox(
              width: double.infinity,
              height: 28,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 34,
                      height: 3.5,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      isOpen
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.keyboard_arrow_up_rounded,
                      size: 16,
                      color: Colors.grey.shade500,
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedContainer(
            duration: _isDraggingShortcut
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: targetBodyHeight,
            clipBehavior: Clip.hardEdge,
            decoration: const BoxDecoration(),
            child: targetBodyHeight <= 0
                ? const SizedBox.shrink()
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < _shortcuts.length; i++)
                          _buildShortcutCard(i, _shortcuts[i]),
                        if (canAddMore) _buildAddShortcutCard(),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildShortcutCard(int index, String label) {
    return Container(
      key: ValueKey('shortcut_card_$index'),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: _awaitingAiResponse ? null : () => _sendTextPrompt(label),
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Colors.black87,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          IconButton(
            key: ValueKey('shortcut_edit_$index'),
            onPressed: _awaitingAiResponse
                ? null
                : () => _showShortcutDialog(editIndex: index),
            icon: Icon(
              Icons.edit_outlined,
              size: 16,
              color: Colors.grey.shade600,
            ),
            visualDensity: VisualDensity.compact,
            tooltip: 'Edit Shortcut',
          ),
        ],
      ),
    );
  }

  Widget _buildAddShortcutCard() {
    return InkWell(
      key: const ValueKey('voice_add_shortcut_button'),
      onTap: _awaitingAiResponse ? null : () => _showShortcutDialog(),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF10B981).withValues(alpha: 0.45),
          ),
        ),
        child: const Center(
          child: Text(
            '+ Pesan khusus',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF047857),
            ),
          ),
        ),
      ),
    );
  }

  String _formatBubbleTimestamp(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(dt.year, dt.month, dt.day);
    final timeStr =
        '${dt.hour.toString().padLeft(2, '0')}.${dt.minute.toString().padLeft(2, '0')}';

    if (today.difference(msgDay).inDays >= 1) {
      const days = [
        'Senin',
        'Selasa',
        'Rabu',
        'Kamis',
        'Jumat',
        'Sabtu',
        'Minggu',
      ];
      final dayName = days[(dt.weekday - 1).clamp(0, 6)];
      final d = dt.day.toString().padLeft(2, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final y = (dt.year % 100).toString().padLeft(2, '0');
      return '$dayName, $d/$m/$y  $timeStr';
    }
    return timeStr;
  }

  Widget _buildChatBubble(VoiceChatMessage msg, double maxBubbleWidth) {
    final timestampLabel = _formatBubbleTimestamp(msg.createdAt);

    if (msg.role == VoiceChatRole.user) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxBubbleWidth),
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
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
              const SizedBox(height: 4),
              Text(
                timestampLabel,
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.white70,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // AI or Error Bubble (left-aligned with compact AI avatar)
    final isError = msg.role == VoiceChatRole.error;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(top: 2, right: 8),
            decoration: BoxDecoration(
              color: isError ? Colors.red.shade50 : const Color(0xFFE0F2FE),
              shape: BoxShape.circle,
              border: Border.all(
                color: isError ? Colors.red.shade200 : const Color(0xFFBAE6FD),
              ),
            ),
            child: isError
                ? const Icon(
                    Icons.error_outline_rounded,
                    size: 15,
                    color: Colors.red,
                  )
                : ClipOval(
                    child: Image.asset(
                      'assets/images/asisten-room.png',
                      width: 28,
                      height: 28,
                      fit: BoxFit.cover,
                    ),
                  ),
          ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(maxWidth: maxBubbleWidth),
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 8),
              decoration: BoxDecoration(
                color: isError
                    ? const Color(0xFFFEF2F2)
                    : const Color(0xFFF3F4F6),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
                border: Border.all(
                  color: isError
                      ? const Color(0xFFFECACA)
                      : Colors.grey.shade200,
                ),
              ),
              child: msg.isTyping
                  ? const _TypingDotsBubble()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildAiBubbleContent(msg),
                        const SizedBox(height: 5),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            timestampLabel,
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade500,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  List<TextSpan> _buildBoldNominalSpans(String text) {
    final matches = RegExp(
      r'(Rp\.?\s*[0-9][0-9\.\,]*|[0-9][0-9\.\,]*\s*(?:ribu|juta|miliar|triliun))',
      caseSensitive: false,
    ).allMatches(text);
    if (matches.isEmpty) {
      return [TextSpan(text: text)];
    }

    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in matches) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(0),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      );
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return spans;
  }

  Widget _buildAiBubbleContent(VoiceChatMessage msg) {
    if (msg.role == VoiceChatRole.error) {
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
              onPressed: _openAssistantSettings,
              icon: const Icon(Icons.key_rounded, size: 16),
              label: const Text('Buka Pengaturan Asisten'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        msg.intent == VoiceIntent.financialQuery
            ? Text.rich(
                TextSpan(
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                  children: _buildBoldNominalSpans(msg.text),
                ),
              )
            : Text(
                msg.text,
                style: const TextStyle(
                  color: Colors.black87,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
        if (msg.visualCard != null &&
            msg.intent != VoiceIntent.financialQuery &&
            msg.intent != VoiceIntent.financialAdvice) ...[
          const SizedBox(height: 10),
          AiVisualCardWidget(data: msg.visualCard!),
        ],
        if (msg.intent == VoiceIntent.transferWallet &&
            msg.transfer != null) ...[
          const SizedBox(height: 10),
          Builder(
            builder: (ctx) {
              final wallets = ctx.read<WalletBloc>().state.wallets;
              final trf = msg.transfer!;
              final srcName =
                  wallets
                      .where((w) => w.id == trf.resolvedSourceWalletId)
                      .firstOrNull
                      ?.name ??
                  trf.sourceWalletHint ??
                  'Dompet Asal';
              final tgtName =
                  wallets
                      .where((w) => w.id == trf.resolvedTargetWalletId)
                      .firstOrNull
                      ?.name ??
                  trf.targetWalletHint ??
                  'Dompet Tujuan';
              return TransferConfirmationCard(
                transfer: trf,
                sourceName: srcName,
                targetName: tgtName,
                isSaved: msg.isSaved,
                isCancelled: msg.isCancelled,
                onConfirm: () => _confirmTransfer(msg.id),
                onCancel: () => _cancelAction(msg.id),
              );
            },
          ),
        ],
        if ((msg.intent == VoiceIntent.editTransaction ||
                msg.intent == VoiceIntent.deleteTransaction) &&
            msg.mutation != null) ...[
          const SizedBox(height: 10),
          MutationConfirmationCard(
            mutation: msg.mutation!,
            isSaved: msg.isSaved,
            isCancelled: msg.isCancelled,
            onConfirm: () => _confirmMutation(msg.id),
            onCancel: () => _cancelAction(msg.id),
          ),
        ],
        if ((msg.intent == VoiceIntent.createReminder ||
                msg.intent == VoiceIntent.editReminder ||
                msg.intent == VoiceIntent.deleteReminder) &&
            msg.reminder != null) ...[
          const SizedBox(height: 10),
          ReminderConfirmationCard(
            reminder: msg.reminder!,
            isSaved: msg.isSaved,
            isCancelled: msg.isCancelled,
            onConfirm: () => _confirmReminder(msg.id),
            onCancel: () => _cancelAction(msg.id),
          ),
        ],
        if (msg.intent == VoiceIntent.manageCategory &&
            msg.categoryAction != null) ...[
          const SizedBox(height: 10),
          if (!msg.isSaved)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _confirmCategoryAction(msg.id),
                icon: const Icon(Icons.check_circle_rounded, size: 18),
                label: const Text('Konfirmasi Perubahan Kategori'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            )
          else
            const Text('Sudah diperbarui ✓'),
        ],
        if ((msg.intent == VoiceIntent.createWallet ||
                msg.intent == VoiceIntent.editWallet ||
                msg.intent == VoiceIntent.deleteWallet) &&
            msg.walletAction != null) ...[
          const SizedBox(height: 10),
          WalletActionConfirmationCard(
            action: msg.walletAction!,
            isSaved: msg.isSaved,
            isCancelled: msg.isCancelled,
            onConfirm: () => _confirmWalletAction(msg.id),
            onCancel: () => _cancelAction(msg.id),
          ),
        ],
        if (msg.intent == VoiceIntent.recordTransaction &&
            msg.transactions.isNotEmpty) ...[
          const SizedBox(height: 10),
          ...List.generate(msg.transactions.length, (index) {
            final tx = msg.transactions[index];
            final isExp = tx.isExpense;
            final color = isExp ? Colors.red : const Color(0xFF10B981);
            final sign = isExp ? '-' : '+';

            return InkWell(
              onTap: msg.isSaved
                  ? null
                  : () => _showEditTransactionModal(msg.id, index),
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
                            isExp
                                ? Icons.arrow_downward_rounded
                                : Icons.arrow_upward_rounded,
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
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!msg.isSaved) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.edit_outlined,
                            size: 14,
                            color: Colors.grey,
                          ),
                          IconButton(
                            onPressed: () =>
                                _removeTransactionFromMessage(msg.id, index),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.redAccent,
                              size: 17,
                            ),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 28,
                              minHeight: 28,
                            ),
                            tooltip: 'Hapus item ini',
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${tx.categoryHint ?? "Lainnya"} • ${tx.walletHint ?? "Dompet Utama"}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$sign${CurrencyFormatter.format(tx.amount)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 4),
          if (msg.isSaved)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.verified_rounded,
                    size: 17,
                    color: Color(0xFF047857),
                  ),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Sudah Tersimpan ✓',
                      style: TextStyle(
                        color: Color(0xFF047857),
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _saveMessageTransactions(msg.id),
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
                  padding: const EdgeInsets.symmetric(
                    vertical: 11,
                    horizontal: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
        ],
        if (msg.suggestedFollowups.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: msg.suggestedFollowups.map((followup) {
              return Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  onTap: _awaitingAiResponse
                      ? null
                      : () => _sendTextPrompt(followup),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Text(
                      followup,
                      softWrap: true,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.black87,
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildInputComposer() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _textController,
      builder: (context, value, _) {
        final hasText = value.text.trim().isNotEmpty;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _textController,
                focusNode: _textFocusNode,
                enabled: !_awaitingAiResponse,
                minLines: 1,
                maxLines: 3,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                style: const TextStyle(fontSize: 13.5, height: 1.35),
                decoration: InputDecoration(
                  hintText: 'Ketik transaksi atau tanya AI...',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: Colors.black38,
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF3F4F6),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: const BorderSide(
                      color: Color(0xFF10B981),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            if (!hasText) ...[
              const SizedBox(width: 8),
              IconButton(
                key: const ValueKey('voice_composer_mic_button'),
                onPressed: _awaitingAiResponse ? null : _startRecording,
                icon: const Icon(Icons.mic_rounded, size: 22),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(
                    0xFF10B981,
                  ).withValues(alpha: 0.12),
                  foregroundColor: const Color(0xFF059669),
                ),
                tooltip: 'Rekam Suara',
              ),
            ],
            const SizedBox(width: 6),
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
      },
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
            decoration: const BoxDecoration(
              color: Colors.red,
              shape: BoxShape.circle,
            ),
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
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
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

class _TypingDotsBubbleState extends State<_TypingDotsBubble>
    with SingleTickerProviderStateMixin {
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

class _ShortcutDialogContent extends StatefulWidget {
  final String initialText;
  final bool isEdit;
  final Future<void> Function()? onDelete;
  final Future<void> Function(String value) onSave;

  const _ShortcutDialogContent({
    required this.initialText,
    required this.isEdit,
    this.onDelete,
    required this.onSave,
  });

  @override
  State<_ShortcutDialogContent> createState() => _ShortcutDialogContentState();
}

class _ShortcutDialogContentState extends State<_ShortcutDialogContent> {
  late final TextEditingController _controller;
  String? _errorText;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final maxDialogHeight = (media.size.height - media.viewInsets.bottom - 32)
        .clamp(180.0, 420.0);

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxDialogHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 14, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.isEdit
                          ? 'Edit Pesan Khusus'
                          : 'Tambah Pesan Khusus',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('shortcut_close_button'),
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.grey),
                    tooltip: 'Tutup',
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: TextField(
                  key: const ValueKey('shortcut_text_field'),
                  controller: _controller,
                  autofocus: true,
                  maxLines: 2,
                  maxLength: 80,
                  decoration: InputDecoration(
                    hintText: 'Misal: Ngopi 25rb pakai QRIS',
                    errorText: _errorText,
                    filled: true,
                    fillColor: const Color(0xFFF9FAFB),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFF10B981),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (widget.isEdit && widget.onDelete != null) ...[
                      OutlinedButton(
                        key: const ValueKey('shortcut_delete_button'),
                        onPressed: _isSubmitting
                            ? null
                            : () async {
                                setState(() => _isSubmitting = true);
                                await widget.onDelete!();
                              },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: BorderSide(
                            color: Colors.redAccent.withValues(alpha: 0.4),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Hapus'),
                      ),
                      const SizedBox(width: 8),
                    ],
                    ElevatedButton(
                      key: const ValueKey('shortcut_save_button'),
                      onPressed: _isSubmitting
                          ? null
                          : () async {
                              final value = _controller.text.trim();
                              if (value.isEmpty) {
                                setState(
                                  () => _errorText =
                                      'Pesan shortcut tidak boleh kosong',
                                );
                                return;
                              }
                              setState(() => _isSubmitting = true);
                              await widget.onSave(value);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Simpan'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
