import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/category/domain/repositories/category_repository.dart';

class CategoryRepositoryImpl implements CategoryRepository {
  final AppDatabase database;
  final Uuid _uuid = const Uuid();

  CategoryRepositoryImpl({required this.database});

  @override
  Future<void> initDefaultCategories() async {
    await database.seedInitialCategoriesIfEmpty();
  }

  @override
  Stream<List<CategoryModel>> watchCategories(String type) {
    return database
        .watchCategoriesByType(type)
        .map((entries) => entries.map(_mapToModel).toList());
  }

  @override
  Future<List<CategoryModel>> getCategories(String type) async {
    final entries = await database.getCategoriesByType(type);
    return entries.map(_mapToModel).toList();
  }

  @override
  Future<CategoryModel> createCustomCategory({
    required String name,
    required String type,
    String? icon,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();

    await database.insertCategory(
      CategoriesCompanion(
        id: Value(id),
        name: Value(name.trim()),
        type: Value(type),
        icon: Value(icon ?? 'category_rounded'),
        isCustom: const Value(true),
        syncStatus: const Value('pending_sync'),
        createdAt: Value(now),
      ),
    );

    return CategoryModel(
      id: id,
      name: name.trim(),
      type: type,
      icon: icon ?? 'category_rounded',
      isCustom: true,
      createdAt: now,
    );
  }

  @override
  Stream<List<CategoryRuleModel>> watchCategoryRules(String parentCategoryId) {
    return database
        .watchCategoryRules(parentCategoryId)
        .map((entries) => entries.map(_mapRuleToModel).toList());
  }

  @override
  Future<List<CategoryRuleModel>> getCategoryRules(
    String parentCategoryId,
  ) async {
    final entries = await database.getCategoryRules(parentCategoryId);
    return entries.map(_mapRuleToModel).toList();
  }

  @override
  Future<List<CategoryRuleModel>> getAllCategoryRules() async {
    final entries = await database.getAllCategoryRules();
    return entries.map(_mapRuleToModel).toList();
  }

  @override
  Future<void> updateCategory({required String categoryId, required String name}) async {
    await database.updateCategory(categoryId: categoryId, name: name);
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    await database.deleteCategory(categoryId);
  }

  @override
  Future<CategoryRuleModel> createCategoryRule({
    required String parentCategoryId,
    required String label,
    required double nominal,
    required String period,
    required String type,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await database.insertCategoryRule(
      CategoryRulesCompanion.insert(
        id: id,
        parentCategoryId: parentCategoryId,
        label: label.trim(),
        nominal: Value(nominal),
        period: Value(period),
        type: type,
        createdAt: Value(now),
        updatedAt: Value(now),
      ),
    );
    return CategoryRuleModel(
      id: id,
      parentCategoryId: parentCategoryId,
      label: label.trim(),
      nominal: nominal,
      period: period,
      type: type,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Future<void> updateCategoryRule({
    required String ruleId,
    required String label,
    required double nominal,
    required String period,
  }) async {
    await database.updateCategoryRule(
      ruleId: ruleId,
      label: label,
      nominal: nominal,
      period: period,
    );
  }

  @override
  Future<void> deleteCategoryRule(String ruleId) async {
    await database.deleteCategoryRule(ruleId);
  }

  @override
  Future<CategoryModel?> findCategoryByKeyword(
    String keyword,
    String type,
  ) async {
    final entry = await database.findCategoryByNameOrKeyword(keyword, type);
    if (entry == null) return null;
    return _mapToModel(entry);
  }

  CategoryRuleModel _mapRuleToModel(CategoryRuleEntry entry) {
    return CategoryRuleModel(
      id: entry.id,
      parentCategoryId: entry.parentCategoryId,
      label: entry.label,
      nominal: entry.nominal,
      period: entry.period,
      type: entry.type,
      isActive: entry.isActive,
      createdAt: entry.createdAt,
      updatedAt: entry.updatedAt,
    );
  }

  CategoryModel _mapToModel(CategoryEntry entry) {
    return CategoryModel(
      id: entry.id,
      userId: entry.userId,
      name: entry.name,
      type: entry.type,
      icon: entry.icon,
      isCustom: entry.isCustom,
      createdAt: entry.createdAt,
    );
  }
}
