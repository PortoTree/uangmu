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
    return database.watchCategoriesByType(type).map(
          (entries) => entries.map(_mapToModel).toList(),
        );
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
  Future<CategoryModel?> findCategoryByKeyword(String keyword, String type) async {
    final entry = await database.findCategoryByNameOrKeyword(keyword, type);
    if (entry == null) return null;
    return _mapToModel(entry);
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

