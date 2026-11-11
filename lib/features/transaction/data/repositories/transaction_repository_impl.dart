import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/transaction/domain/repositories/transaction_repository.dart';

class TransactionRepositoryImpl implements TransactionRepository {
  final AppDatabase database;
  final Uuid _uuid = const Uuid();

  TransactionRepositoryImpl({required this.database});

  @override
  Stream<List<TransactionModel>> watchRecentTransactions({int limit = 50}) {
    return database.watchRecentTransactions(limit: limit).map(
          (rows) => rows.map(_mapToModel).toList(),
        );
  }

  @override
  Future<List<TransactionModel>> getRecentTransactions({int limit = 50}) async {
    final rows = await database.getRecentTransactions(limit: limit);
    return rows.map(_mapToModel).toList();
  }

  @override
  Future<void> createTransaction({
    required String walletId,
    String? categoryId,
    required String type,
    required double amount,
    String? notes,
    required DateTime transactionDate,
    String? rawVoiceTranscript,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();

    await database.insertTransactionAtomic(
      TransactionsCompanion(
        id: Value(id),
        walletId: Value(walletId),
        categoryId: Value(categoryId),
        type: Value(type),
        amount: Value(amount),
        notes: Value(notes?.trim()),
        transactionDate: Value(transactionDate),
        rawVoiceTranscript: Value(rawVoiceTranscript),
        syncStatus: const Value('pending_sync'),
        createdAt: Value(now),
      ),
    );
  }

  @override
  Future<void> createBatchTransactions(List<TransactionDraft> batchDrafts) async {
    final now = DateTime.now();
    final companions = batchDrafts.map((draft) {
      return TransactionsCompanion(
        id: Value(_uuid.v4()),
        walletId: Value(draft.walletId),
        categoryId: Value(draft.categoryId),
        type: Value(draft.type),
        amount: Value(draft.amount),
        notes: Value(draft.notes?.trim()),
        transactionDate: Value(draft.transactionDate),
        rawVoiceTranscript: Value(draft.rawVoiceTranscript),
        syncStatus: const Value('pending_sync'),
        createdAt: Value(now),
      );
    }).toList();

    await database.insertBatchTransactionsAtomic(companions);
  }

  @override
  Future<void> deleteTransaction(String transactionId) async {
    await database.deleteTransactionAtomic(transactionId);
  }

  TransactionModel _mapToModel(TransactionWithDetails row) {
    return TransactionModel(
      id: row.transaction.id,
      userId: row.transaction.userId,
      walletId: row.transaction.walletId,
      categoryId: row.transaction.categoryId,
      type: row.transaction.type,
      amount: row.transaction.amount,
      notes: row.transaction.notes,
      transactionDate: row.transaction.transactionDate,
      rawVoiceTranscript: row.transaction.rawVoiceTranscript,
      createdAt: row.transaction.createdAt,
      wallet: WalletModel(
        id: row.wallet.id,
        userId: row.wallet.userId,
        name: row.wallet.name,
        type: row.wallet.type,
        balance: row.wallet.balance,
        isDefault: row.wallet.isDefault,
        isActive: row.wallet.isActive,
        createdAt: row.wallet.createdAt,
        updatedAt: row.wallet.updatedAt,
      ),
      category: row.category != null
          ? CategoryModel(
              id: row.category!.id,
              userId: row.category!.userId,
              name: row.category!.name,
              type: row.category!.type,
              icon: row.category!.icon,
              isCustom: row.category!.isCustom,
              createdAt: row.category!.createdAt,
            )
          : null,
    );
  }
}

