class WalletModel {
  final String id;
  final String? userId;
  final String name;
  final String type; // cash, bank, ewallet, other
  final double balance;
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
    this.isDefault = false,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  WalletModel copyWith({
    String? id,
    String? userId,
    String? name,
    String? type,
    double? balance,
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
      isDefault: isDefault ?? this.isDefault,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

