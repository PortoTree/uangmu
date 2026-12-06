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
  Future<void> updateCategory({required String categoryId, required String name});
  Future<void> deleteCategory(String categoryId);
  Stream<List<CategoryRuleModel>> watchCategoryRules(String parentCategoryId);
  Future<List<CategoryRuleModel>> getCategoryRules(String parentCategoryId);
  Future<List<CategoryRuleModel>> getAllCategoryRules();
  Future<CategoryRuleModel> createCategoryRule({
    required String parentCategoryId,
    required String label,
    required double nominal,
    required String period,
    required String type,
  });
  Future<void> updateCategoryRule({
    required String ruleId,
    required String label,
    required double nominal,
    required String period,
  });
  Future<void> deleteCategoryRule(String ruleId);
}
