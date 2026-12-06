class CategoryRuleModel {
  final String id;
  final String parentCategoryId;
  final String label;
  final double nominal;
  final String period; // daily, weekly, monthly
  final String type; // income, expense
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CategoryRuleModel({
    required this.id,
    required this.parentCategoryId,
    required this.label,
    required this.nominal,
    required this.period,
    required this.type,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  CategoryRuleModel copyWith({
    String? label,
    double? nominal,
    String? period,
    bool? isActive,
  }) {
    return CategoryRuleModel(
      id: id,
      parentCategoryId: parentCategoryId,
      label: label ?? this.label,
      nominal: nominal ?? this.nominal,
      period: period ?? this.period,
      type: type,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }
}

class CategoryModel {
  final String id;
  final String? userId;
  final String name;
  final String type; // income, expense
  final String? icon;
  final bool isCustom;
  final DateTime createdAt;

  const CategoryModel({
    required this.id,
    this.userId,
    required this.name,
    required this.type,
    this.icon,
    this.isCustom = false,
    required this.createdAt,
  });
}
