import '../models/category_model.dart';

abstract class CategoryRepository {
  Future<void> initDefaultCategories();
  Stream<List<CategoryModel>> watchCategories(String type);
  Future<List<CategoryModel>> getCategories(String type);
  Future<CategoryModel> createCustomCategory({
    required String name,
    required String type,
    String? icon,
  });
  Future<CategoryModel?> findCategoryByKeyword(String keyword, String type);
}

