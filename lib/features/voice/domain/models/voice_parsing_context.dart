import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import '../services/financial_snapshot_builder.dart';
import 'ai_persona.dart';

class VoiceChatTurn {
  final String role; // 'user' | 'ai'
  final String text;

  const VoiceChatTurn({
    required this.role,
    required this.text,
  });
}

class VoiceParsingContext {
  final List<WalletModel> wallets;
  final List<CategoryModel> categories;
  final DateTime? referenceDate;
  final AiPersona persona;
  final FinancialSnapshot? financialSnapshot;
  final List<VoiceChatTurn> recentChatHistory;
  final List<TransactionModel> recentTransactions;

  const VoiceParsingContext({
    required this.wallets,
    required this.categories,
    this.referenceDate,
    this.persona = AiPersona.supportiveFriend,
    this.financialSnapshot,
    this.recentChatHistory = const [],
    this.recentTransactions = const [],
  });
}
