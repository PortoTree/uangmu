import 'package:equatable/equatable.dart';
import '../../domain/models/transaction_model.dart';
import '../../../category/domain/models/category_model.dart';

enum TransactionStatus { initial, loading, loaded, error }

class TransactionState extends Equatable {
  final TransactionStatus status;
  final List<TransactionModel> transactions;
  final List<CategoryModel> categories;
  final String currentCategoryType;
  final String? errorMessage;

  const TransactionState({
    this.status = TransactionStatus.initial,
    this.transactions = const [],
    this.categories = const [],
    this.currentCategoryType = 'expense',
    this.errorMessage,
  });

  TransactionState copyWith({
    TransactionStatus? status,
    List<TransactionModel>? transactions,
    List<CategoryModel>? categories,
    String? currentCategoryType,
    String? errorMessage,
  }) {
    return TransactionState(
      status: status ?? this.status,
      transactions: transactions ?? this.transactions,
      categories: categories ?? this.categories,
      currentCategoryType: currentCategoryType ?? this.currentCategoryType,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, transactions, categories, currentCategoryType, errorMessage];
}

