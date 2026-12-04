import 'package:equatable/equatable.dart';
import '../../domain/models/transaction_model.dart';
import '../../domain/repositories/transaction_repository.dart';

abstract class TransactionEvent extends Equatable {
  const TransactionEvent();

  @override
  List<Object?> get props => [];
}

class LoadTransactionsEvent extends TransactionEvent {
  const LoadTransactionsEvent();
}

class TransactionsUpdatedEvent extends TransactionEvent {
  final List<TransactionModel> transactions;

  const TransactionsUpdatedEvent(this.transactions);

  @override
  List<Object?> get props => [transactions];
}

class LoadCategoriesEvent extends TransactionEvent {
  final String type; // income or expense

  const LoadCategoriesEvent({this.type = 'expense'});

  @override
  List<Object?> get props => [type];
}

class CreateTransactionEvent extends TransactionEvent {
  final String walletId;
  final String? categoryId;
  final String type;
  final double amount;
  final String? notes;
  final DateTime transactionDate;

  const CreateTransactionEvent({
    required this.walletId,
    this.categoryId,
    required this.type,
    required this.amount,
    this.notes,
    required this.transactionDate,
  });

  @override
  List<Object?> get props => [walletId, categoryId, type, amount, notes, transactionDate];
}

class CreateBatchTransactionsEvent extends TransactionEvent {
  final List<TransactionDraft> drafts;

  const CreateBatchTransactionsEvent(this.drafts);

  @override
  List<Object?> get props => [drafts];
}

class DeleteTransactionEvent extends TransactionEvent {
  final String transactionId;

  const DeleteTransactionEvent(this.transactionId);

  @override
  List<Object?> get props => [transactionId];
}

class CreateTransferEvent extends TransactionEvent {
  final String sourceWalletId;
  final String targetWalletId;
  final double amount;
  final String? notes;
  final DateTime transactionDate;
  final String? rawVoiceTranscript;

  const CreateTransferEvent({
    required this.sourceWalletId,
    required this.targetWalletId,
    required this.amount,
    this.notes,
    required this.transactionDate,
    this.rawVoiceTranscript,
  });

  @override
  List<Object?> get props => [
        sourceWalletId,
        targetWalletId,
        amount,
        notes,
        transactionDate,
        rawVoiceTranscript,
      ];
}

class UpdateTransactionEvent extends TransactionEvent {
  final String transactionId;
  final String walletId;
  final String? targetWalletId;
  final String? categoryId;
  final String type;
  final double amount;
  final String? notes;
  final DateTime transactionDate;

  const UpdateTransactionEvent({
    required this.transactionId,
    required this.walletId,
    this.targetWalletId,
    this.categoryId,
    required this.type,
    required this.amount,
    this.notes,
    required this.transactionDate,
  });

  @override
  List<Object?> get props => [
        transactionId,
        walletId,
        targetWalletId,
        categoryId,
        type,
        amount,
        notes,
        transactionDate,
      ];
}
