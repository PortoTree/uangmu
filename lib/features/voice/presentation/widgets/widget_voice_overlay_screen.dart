import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../category/domain/models/category_model.dart';
import '../../../category/domain/repositories/category_repository.dart';
import '../../../settings/domain/repositories/settings_repository.dart';
import '../../../transaction/domain/models/transaction_model.dart';
import '../../../transaction/domain/repositories/transaction_repository.dart';
import '../../../transaction/presentation/bloc/transaction_bloc.dart';
import '../../../transaction/presentation/bloc/transaction_event.dart';
import '../../../wallet/presentation/bloc/wallet_bloc.dart';
import '../../../market/domain/models/market_asset.dart';
import '../../../market/domain/repositories/market_repository.dart';
import '../../../wallet/presentation/bloc/wallet_event.dart';
import '../../data/services/voice_chat_storage.dart';
import '../../data/services/assistant_memory_storage.dart';
import '../../domain/models/parsed_voice_result.dart';
import '../../domain/models/voice_chat_message.dart';
import '../../domain/models/voice_parsing_context.dart';
import '../../domain/services/financial_snapshot_builder.dart';
import '../bloc/voice_bloc.dart';
import '../bloc/voice_event.dart';
import '../bloc/voice_state.dart';

enum _OverlayPhase { recording, processing, done, error }

class WidgetVoiceOverlayScreen extends StatefulWidget {
  const WidgetVoiceOverlayScreen({super.key});

  @override
  State<WidgetVoiceOverlayScreen> createState() =>
      _WidgetVoiceOverlayScreenState();
}

class _WidgetVoiceOverlayScreenState extends State<WidgetVoiceOverlayScreen>
    with WidgetsBindingObserver {
  static const _widgetChannel = MethodChannel('com.uangmu.uangmu/widget');

  _OverlayPhase _phase = _OverlayPhase.recording;
  String? _transcript;
  String? _replyText;
  String? _errorText;
  int _seconds = 0;
  Timer? _timer;
  bool _isBackgrounded = false;
  bool _hasPendingTransaction = false;
  ParsedVoiceResult? _parsedResult;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startRecording();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isBg =
        state == AppLifecycleState.paused || state == AppLifecycleState.hidden;
    _isBackgrounded = isBg;
    if (isBg && _phase == _OverlayPhase.processing) {
      _widgetChannel
          .invokeMethod<void>('showProcessingNotification')
          .catchError((_) {});
    }
  }

  Future<void> _closeOverlay() async {
    _timer?.cancel();
    try {
      await _widgetChannel.invokeMethod<void>('closeOverlay');
    } catch (_) {
      if (mounted) {
        SystemNavigator.pop();
      }
    }
  }

  Future<void> _moveToBack() async {
    if (_phase == _OverlayPhase.processing) {
      _widgetChannel
          .invokeMethod<void>('showProcessingNotification')
          .catchError((_) {});
    }
    try {
      await _widgetChannel.invokeMethod<void>('moveToBack');
    } catch (_) {}
  }

  Future<void> _confirmTransactions() async {
    final result = _parsedResult;
    if (result == null || result.transactions.isEmpty) {
      await _closeOverlay();
      return;
    }

    final txRepo = context.read<TransactionRepository>();
    final categoryRepo = context.read<CategoryRepository>();
    final wallets = context.read<WalletBloc>().state.wallets;
    final defaultWalletId = wallets.isNotEmpty ? wallets.first.id : '1';
    final expenseCats = await categoryRepo.getCategories('expense');
    final incomeCats = await categoryRepo.getCategories('income');
    final allCats = [...expenseCats, ...incomeCats];

    for (final tx in result.transactions) {
      final walletId = tx.resolvedWalletId ?? defaultWalletId;
      final catId =
          tx.resolvedCategoryId ??
          (allCats.isNotEmpty ? allCats.first.id : null);

      await txRepo.createTransaction(
        walletId: walletId,
        categoryId: catId,
        type: tx.type.name,
        amount: tx.amount,
        notes: tx.notes.isNotEmpty ? tx.notes : result.rawTranscript,
        transactionDate: tx.resolvedDate,
        rawVoiceTranscript: result.rawTranscript,
      );
    }

    final chatStorage = VoiceChatStorage();
    final messages = await chatStorage.loadMessages();
    if (messages.isNotEmpty) {
      final idx = messages.lastIndexWhere(
        (m) => m.role == VoiceChatRole.ai && !m.isSaved,
      );
      if (idx != -1) {
        messages[idx] = messages[idx].copyWith(isSaved: true);
        await chatStorage.saveMessages(messages);
      }
    }

    if (!mounted) return;
    context.read<TransactionBloc>().add(const LoadTransactionsEvent());
    final walletBloc = context.read<WalletBloc>();
    walletBloc.add(const LoadWalletsEvent());
    final updatedState = await walletBloc.stream.first.timeout(
      const Duration(seconds: 2),
      onTimeout: () => walletBloc.state,
    );

    final updatedWallets = updatedState.wallets;
    if (updatedWallets.isNotEmpty) {
      final balance = updatedWallets.first.balance;
      final formatted =
          'Rp. ${balance.toInt().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
      await _widgetChannel
          .invokeMethod<void>('updateWidgetBalance', {'balance': formatted})
          .catchError((_) {});
    }

    await _closeOverlay();
  }

  Future<void> _startRecording() async {
    setState(() {
      _phase = _OverlayPhase.recording;
      _errorText = null;
      _seconds = 0;
    });

    final tempDir = await getTemporaryDirectory();
    final audioPath =
        '${tempDir.path}/widget_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    if (!mounted) return;

    context.read<VoiceBloc>().add(
      StartRecordingVoiceEvent(tempPath: audioPath),
    );

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _phase == _OverlayPhase.recording) {
        setState(() => _seconds++);
      }
    });
  }

  Future<void> _cancelAndClose() async {
    _timer?.cancel();
    if (mounted) {
      context.read<VoiceBloc>().add(const CancelRecordingVoiceEvent());
    }
    await _closeOverlay();
  }

  Future<VoiceParsingContext> _buildParsingContext() async {
    final settingsRepo = context.read<SettingsRepository>();
    final categoryRepo = context.read<CategoryRepository>();
    final txRepo = context.read<TransactionRepository>();
    final wallets = context.read<WalletBloc>().state.wallets;
    final expenseCats = await categoryRepo.getCategories('expense');
    final incomeCats = await categoryRepo.getCategories('income');
    final categories = [...expenseCats, ...incomeCats];
    final persona = await settingsRepo.getAiPersona();

    const snapshotBuilder = FinancialSnapshotBuilder();
    final snapshot = await snapshotBuilder.buildFromRepository(
      wallets: wallets,
      transactionRepository: txRepo,
    );

    final marketRepo = context.read<MarketRepository>();
    final assistantInstruction = await settingsRepo.getAssistantInstruction();
    final assistantMemory = await const AssistantMemoryStorage().loadMemory();
    List<CategoryRuleModel> categoryRules = const [];
    try {
      categoryRules = await context.read<CategoryRepository>().getAllCategoryRules();
    } catch (_) {}
    List<MarketAsset> marketAssets = const [];
    try {
      marketAssets = await marketRepo.getAllAssets();
    } catch (_) {}

    return VoiceParsingContext(
      wallets: wallets,
      categories: categories,
      financialSnapshot: snapshot,
      persona: persona,
      marketAssets: marketAssets,
      categoryRules: categoryRules,
      assistantInstruction: assistantInstruction,
      assistantMemory: assistantMemory,
    );
  }

  Future<void> _stopAndProcess() async {
    _timer?.cancel();
    setState(() {
      _phase = _OverlayPhase.processing;
    });

    final parsingContext = await _buildParsingContext();
    if (!mounted) return;
    context.read<VoiceBloc>().add(
      StopRecordingVoiceEvent(context: parsingContext),
    );
  }

  Future<void> _onVoiceSuccess(VoiceSuccess state) async {
    final result = state.result;
    final reply = result.conversationalResponse?.trim().isNotEmpty == true
        ? result.conversationalResponse!.trim()
        : 'Perintah diproses.';

    final chatStorage = VoiceChatStorage();
    final history = await chatStorage.loadMessages();
    final now = DateTime.now();
    final updatedHistory = [
      ...history,
      VoiceChatMessage(
        id: 'w_user_${now.millisecondsSinceEpoch}',
        role: VoiceChatRole.user,
        text: result.rawTranscript.trim().isNotEmpty
            ? result.rawTranscript.trim()
            : 'Pesan suara',
        isVoice: true,
      ),
      VoiceChatMessage.fromParsedVoiceResult(
        result,
        id: 'w_ai_${now.millisecondsSinceEpoch + 1}',
      ),
    ];
    await chatStorage.saveMessages(updatedHistory);

    if (!mounted) return;
    context.read<TransactionBloc>().add(const LoadTransactionsEvent());
    context.read<WalletBloc>().add(const LoadWalletsEvent());
    final wallets = context.read<WalletBloc>().state.wallets;
    if (wallets.isNotEmpty) {
      final balance = wallets.first.balance;
      final formatted =
          'Rp. ${balance.toInt().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
      _widgetChannel
          .invokeMethod<void>('updateWidgetBalance', {'balance': formatted})
          .catchError((_) {});
    }

    final needsConfirm =
        result.transactions.isNotEmpty ||
        result.transfer != null ||
        result.mutation != null ||
        result.walletAction != null ||
        result.categoryAction != null ||
        result.reminder != null;

    setState(() {
      _phase = _OverlayPhase.done;
      _transcript = result.rawTranscript;
      _replyText = reply;
      _parsedResult = result;
      _hasPendingTransaction = result.transactions.isNotEmpty;
    });
    await const AssistantMemoryStorage().rememberTurn(
      userText: result.rawTranscript,
      assistantText: reply,
    );

    if (_isBackgrounded) {
      _widgetChannel
          .invokeMethod<void>('showResultNotification', {
            'title': 'Temansly Voice AI',
            'body': reply,
          })
          .catchError((_) {});
    }

    if (needsConfirm && mounted) {
      final autoConfirm = await context
          .read<SettingsRepository>()
          .isAutoConfirmEnabled();
      if (autoConfirm && mounted) {
        if (result.transactions.isNotEmpty) {
          await _confirmTransactions();
        } else if (result.transfer != null) {
          await _confirmTransferFromOverlay(result.transfer!);
        } else if (result.mutation != null) {
          await _confirmMutationFromOverlay(result.mutation!);
        } else if (result.walletAction != null) {
          await _confirmWalletActionFromOverlay(result.walletAction!);
        } else if (result.categoryAction != null) {
          await _confirmCategoryActionFromOverlay(result.categoryAction!);
        } else {
          await _closeOverlay();
        }
      }
    }
  }

  Future<void> _confirmCategoryActionFromOverlay(ParsedCategoryAction action) async {
    final repo = context.read<CategoryRepository>();
    if (action.target == 'category') {
      if (action.action == 'create') {
        await repo.createCustomCategory(
          name: action.name ?? action.categoryHint ?? action.label ?? '',
          type: action.type,
        );
      } else if (action.action == 'edit' && action.resolvedCategoryId != null) {
        await repo.updateCategory(
          categoryId: action.resolvedCategoryId!,
          name: action.name ?? action.label ?? action.categoryHint ?? '',
        );
      } else if (action.action == 'delete' && action.resolvedCategoryId != null) {
        await repo.deleteCategory(action.resolvedCategoryId!);
      }
    } else {
      if (action.action == 'create') {
        var categoryId = action.resolvedCategoryId;
        if (categoryId == null && (action.categoryHint ?? '').trim().isNotEmpty) {
          final found = await repo.findCategoryByKeyword(action.categoryHint!, action.type);
          if (found != null) {
            categoryId = found.id;
          } else {
            categoryId = (await repo.createCustomCategory(
              name: action.categoryHint!,
              type: action.type,
            )).id;
          }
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
    await _closeOverlay();
  }

  Future<void> _confirmTransferFromOverlay(ParsedTransferItem transfer) async {
    final sourceId = transfer.resolvedSourceWalletId;
    final targetId = transfer.resolvedTargetWalletId;
    if (sourceId == null ||
        targetId == null ||
        sourceId == targetId ||
        transfer.amount <= 0) {
      await _closeOverlay();
      return;
    }

    await context.read<TransactionRepository>().createTransfer(
      sourceWalletId: sourceId,
      targetWalletId: targetId,
      amount: transfer.amount,
      notes: transfer.notes,
      transactionDate: transfer.resolvedDate,
      rawVoiceTranscript: _parsedResult?.rawTranscript,
    );
    if (!mounted) return;
    context.read<TransactionBloc>().add(const LoadTransactionsEvent());
    context.read<WalletBloc>().add(const LoadWalletsEvent());
    await _closeOverlay();
  }

  Future<void> _confirmMutationFromOverlay(
    ParsedTransactionMutation mutation,
  ) async {
    final transactionId = mutation.targetTransactionId;
    if (transactionId == null || transactionId.isEmpty) {
      await _closeOverlay();
      return;
    }

    final repository = context.read<TransactionRepository>();
    if (mutation.isDelete) {
      await repository.deleteTransaction(transactionId);
    } else {
      final wallets = context.read<WalletBloc>().state.wallets;
      final walletId =
          mutation.resolvedWalletId ??
          mutation.originalWalletId ??
          (wallets.isNotEmpty ? wallets.first.id : null);
      final amount = mutation.newAmount ?? mutation.originalAmount;
      if (walletId == null || amount == null || amount <= 0) {
        await _closeOverlay();
        return;
      }
      await repository.updateTransaction(
        transactionId: transactionId,
        walletId: walletId,
        targetWalletId: mutation.originalTargetWalletId,
        categoryId: mutation.resolvedCategoryId ?? mutation.originalCategoryId,
        type: (mutation.targetType ?? TransactionType.expense).value,
        amount: amount,
        notes: mutation.newNotes ?? mutation.originalNotes,
        transactionDate:
            mutation.newDate ?? mutation.originalDate ?? DateTime.now(),
      );
    }

    if (!mounted) return;
    context.read<TransactionBloc>().add(const LoadTransactionsEvent());
    context.read<WalletBloc>().add(const LoadWalletsEvent());
    await _closeOverlay();
  }

  Future<void> _confirmWalletActionFromOverlay(
    ParsedWalletAction action,
  ) async {
    final walletBloc = context.read<WalletBloc>();
    switch (action.action) {
      case 'create':
        final name = (action.name ?? action.walletHint ?? '').trim();
        if (name.isNotEmpty) {
          walletBloc.add(
            CreateWalletEvent(
              name: name,
              type: action.type ?? 'cash',
              initialBalance: action.balance ?? 0,
            ),
          );
        }
        break;
      case 'edit':
        final walletId = action.resolvedWalletId;
        if (walletId != null) {
          final existing = walletBloc.state.wallets
              .where((w) => w.id == walletId)
              .firstOrNull;
          if (existing != null) {
            walletBloc.add(
              UpdateWalletEvent(
                walletId: walletId,
                name: (action.name ?? existing.name).trim(),
                type: action.type ?? existing.type,
                balance: action.balance ?? existing.balance,
                targetAmount: existing.targetAmount,
              ),
            );
            if (action.isDefault == true) {
              walletBloc.add(SetDefaultWalletEvent(walletId));
            }
          }
        }
        break;
      case 'delete':
        final walletId = action.resolvedWalletId;
        if (walletId != null) {
          walletBloc.add(DeleteWalletEvent(walletId));
        }
        break;
    }
    await _closeOverlay();
  }

  @override
  Widget build(BuildContext context) {
    final formattedTime =
        '${(_seconds ~/ 60).toString().padLeft(2, '0')}:${(_seconds % 60).toString().padLeft(2, '0')}';

    return BlocListener<VoiceBloc, VoiceState>(
      listener: (context, state) {
        if (state is VoiceSuccess) {
          _onVoiceSuccess(state);
        } else if (state is VoiceError) {
          setState(() {
            _phase = _OverlayPhase.error;
            _errorText = state.message;
          });
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _phase == _OverlayPhase.processing ? null : _cancelAndClose,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GestureDetector(
              onTap: () {},
              child: SafeArea(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FCFF),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFFDCE8F5),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF174E9B).withValues(alpha: 0.16),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE4F3FF),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.mic_rounded,
                              color: AppColors.primaryDark,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Temansly Voice AI',
                              style: TextStyle(
                                color: Color(0xFF17365F),
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _phase == _OverlayPhase.processing
                                ? _moveToBack
                                : _cancelAndClose,
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Color(0xFF64748B),
                              size: 20,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_phase == _OverlayPhase.recording) ...[
                        Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: Color(0xFFEF4444),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Mendengarkan...  $formattedTime',
                              style: const TextStyle(
                                color: Color(0xFF334155),
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _cancelAndClose,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF475569),
                                  side: BorderSide(
                                    color: const Color(0xFFD1DCEB),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                                child: const Text('Batal'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: ElevatedButton.icon(
                                onPressed: _stopAndProcess,
                                icon: const Icon(Icons.send_rounded, size: 18),
                                label: const Text('Selesai & Kirim'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else if (_phase == _OverlayPhase.processing) ...[
                        const Row(
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Color(0xFF38BDF8),
                              ),
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Memproses perintah suara...',
                                style: TextStyle(
                                  color: Color(0xFF334155),
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else if (_phase == _OverlayPhase.done) ...[
                        if (_transcript != null &&
                            _transcript!.trim().isNotEmpty) ...[
                          Text(
                            '"${_transcript!.trim()}"',
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Text(
                          _replyText ?? 'Selesai.',
                          style: const TextStyle(
                            color: Color(0xFF17365F),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            if (_hasPendingTransaction) ...[
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _closeOverlay,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF475569),
                                    side: BorderSide(
                                      color: const Color(0xFFD1DCEB),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                  ),
                                  child: const Text('Tutup'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton.icon(
                                  onPressed: _confirmTransactions,
                                  icon: const Icon(
                                    Icons.check_circle_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Konfirmasi Transaksi'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                  ),
                                ),
                              ),
                            ] else
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: _closeOverlay,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                  ),
                                  child: const Text('Tutup'),
                                ),
                              ),
                          ],
                        ),
                      ] else ...[
                        Text(
                          _errorText ?? 'Terjadi kesalahan.',
                          style: const TextStyle(
                            color: Color(0xFFB91C1C),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _closeOverlay,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF475569),
                                  side: BorderSide(
                                    color: const Color(0xFFD1DCEB),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text('Tutup'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _startRecording,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text('Coba Lagi'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
