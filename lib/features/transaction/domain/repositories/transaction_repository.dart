import '../models/transaction_model.dart';

abstract class TransactionRepository {
  Stream<List<TransactionModel>> watchRecentTransactions({int limit = 50});
  Future<List<TransactionModel>> getRecentTransactions({int limit = 50});
  Future<void> createTransaction({
    required String walletId,
    String? categoryId,
    required String type,
    required double amount,
    String? notes,
    required DateTime transactionDate,
    String? rawVoiceTranscript,
  });
  Future<void> createBatchTransactions(List<TransactionDraft> batchDrafts);
  Future<void> deleteTransaction(String transactionId);
}

class TransactionDraft {
  final String walletId;
  final String? categoryId;
  final String type;
  final double amount;
  final String? notes;
  final DateTime transactionDate;
  final String? rawVoiceTranscript;

  const TransactionDraft({
    required this.walletId,
    this.categoryId,
    required this.type,
    required this.amount,
    this.notes,
    required this.transactionDate,
    this.rawVoiceTranscript,
  });
}

