class WalletModel {
  final String id;
  final String? userId;
  final String name;
  final String type; // cash, bank, ewallet, other, savings
  final double balance;
  final double? targetAmount;
  final bool isDefault;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const WalletModel({
    required this.id,
    this.userId,
    required this.name,
    this.type = 'cash',
    this.balance = 0.0,
    this.targetAmount,
    this.isDefault = false,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isSavings => type.toLowerCase() == 'savings';

  double get savingsProgress {
    if (targetAmount == null || targetAmount! <= 0) return 0.0;
    return (balance / targetAmount!).clamp(0.0, 1.0);
  }

  WalletModel copyWith({
    String? id,
    String? userId,
    String? name,
    String? type,
    double? balance,
    double? targetAmount,
    bool? isDefault,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return WalletModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      type: type ?? this.type,
      balance: balance ?? this.balance,
      targetAmount: targetAmount ?? this.targetAmount,
      isDefault: isDefault ?? this.isDefault,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

