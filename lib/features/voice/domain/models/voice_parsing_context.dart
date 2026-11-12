import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';

class VoiceParsingContext {
  final List<WalletModel> wallets;
  final List<CategoryModel> categories;
  final DateTime? referenceDate;

  const VoiceParsingContext({
    required this.wallets,
    required this.categories,
    this.referenceDate,
  });
}

