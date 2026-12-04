import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/repositories/transaction_repository.dart';
import '../../../category/domain/repositories/category_repository.dart';
import 'transaction_event.dart';
import 'transaction_state.dart';

class TransactionBloc extends Bloc<TransactionEvent, TransactionState> {
  final TransactionRepository transactionRepository;
  final CategoryRepository categoryRepository;
  StreamSubscription? _transactionsSubscription;

  TransactionBloc({
    required this.transactionRepository,
    required this.categoryRepository,
  }) : super(const TransactionState()) {
    on<LoadTransactionsEvent>(_onLoadTransactions);
    on<TransactionsUpdatedEvent>(_onTransactionsUpdated);
    on<LoadCategoriesEvent>(_onLoadCategories);
    on<CreateTransactionEvent>(_onCreateTransaction);
    on<CreateBatchTransactionsEvent>(_onCreateBatchTransactions);
    on<CreateTransferEvent>(_onCreateTransfer);
    on<UpdateTransactionEvent>(_onUpdateTransaction);
    on<DeleteTransactionEvent>(_onDeleteTransaction);

    // Watch transactions stream
    _transactionsSubscription = transactionRepository.watchRecentTransactions().listen((txs) {
      add(TransactionsUpdatedEvent(txs));
    });
  }

  Future<void> _onLoadTransactions(
    LoadTransactionsEvent event,
    Emitter<TransactionState> emit,
  ) async {
    emit(state.copyWith(status: TransactionStatus.loading));
    try {
      final txs = await transactionRepository.getRecentTransactions();
      final cats = await categoryRepository.getCategories(state.currentCategoryType);
      emit(state.copyWith(
        status: TransactionStatus.loaded,
        transactions: txs,
        categories: cats,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: TransactionStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  void _onTransactionsUpdated(
    TransactionsUpdatedEvent event,
    Emitter<TransactionState> emit,
  ) {
    emit(state.copyWith(
      status: TransactionStatus.loaded,
      transactions: event.transactions,
    ));
  }

  Future<void> _onLoadCategories(
    LoadCategoriesEvent event,
    Emitter<TransactionState> emit,
  ) async {
    try {
      final cats = await categoryRepository.getCategories(event.type);
      emit(state.copyWith(
        categories: cats,
        currentCategoryType: event.type,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: TransactionStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<void> _onCreateTransaction(
    CreateTransactionEvent event,
    Emitter<TransactionState> emit,
  ) async {
    try {
      await transactionRepository.createTransaction(
        walletId: event.walletId,
        categoryId: event.categoryId,
        type: event.type,
        amount: event.amount,
        notes: event.notes,
        transactionDate: event.transactionDate,
      );
    } catch (e) {
      emit(state.copyWith(
        status: TransactionStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<void> _onCreateBatchTransactions(
    CreateBatchTransactionsEvent event,
    Emitter<TransactionState> emit,
  ) async {
    try {
      await transactionRepository.createBatchTransactions(event.drafts);
    } catch (e) {
      emit(state.copyWith(
        status: TransactionStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<void> _onCreateTransfer(
    CreateTransferEvent event,
    Emitter<TransactionState> emit,
  ) async {
    try {
      await transactionRepository.createTransfer(
        sourceWalletId: event.sourceWalletId,
        targetWalletId: event.targetWalletId,
        amount: event.amount,
        notes: event.notes,
        transactionDate: event.transactionDate,
        rawVoiceTranscript: event.rawVoiceTranscript,
      );
    } catch (e) {
      emit(state.copyWith(
        status: TransactionStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<void> _onUpdateTransaction(
    UpdateTransactionEvent event,
    Emitter<TransactionState> emit,
  ) async {
    try {
      await transactionRepository.updateTransaction(
        transactionId: event.transactionId,
        walletId: event.walletId,
        targetWalletId: event.targetWalletId,
        categoryId: event.categoryId,
        type: event.type,
        amount: event.amount,
        notes: event.notes,
        transactionDate: event.transactionDate,
      );
    } catch (e) {
      emit(state.copyWith(
        status: TransactionStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<void> _onDeleteTransaction(
    DeleteTransactionEvent event,
    Emitter<TransactionState> emit,
  ) async {
    try {
      await transactionRepository.deleteTransaction(event.transactionId);
    } catch (e) {
      emit(state.copyWith(
        status: TransactionStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  @override
  Future<void> close() {
    _transactionsSubscription?.cancel();
    return super.close();
  }
}

