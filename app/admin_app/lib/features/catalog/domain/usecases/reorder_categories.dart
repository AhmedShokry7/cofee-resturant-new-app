import 'package:admin_app/core/catalog/category_repository.dart';

class ReorderCategoriesUseCase {
  const ReorderCategoriesUseCase(this._repository);

  final CategoryRepository _repository;

  Future<void> call(List<String> categoryIds) =>
      _repository.reorderCategories(categoryIds);
}
