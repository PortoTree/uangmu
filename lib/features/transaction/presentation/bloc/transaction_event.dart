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
