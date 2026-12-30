import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/recipe.dart';
import '../repositories/catalog_repository.dart';

final recipesProvider = StreamProvider.autoDispose<List<Recipe>>((ref) {
  return ref.watch(catalogRepositoryProvider).watchRecipes();
});

final activeCategoriesProvider =
    StreamProvider.autoDispose<List<String>>((ref) {
  return ref.watch(catalogRepositoryProvider).watchActiveCategories();
});
