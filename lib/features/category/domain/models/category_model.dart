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

