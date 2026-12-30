import '../models/todo_item.dart';
import 'ingredient_matcher.dart';

/// Alışveriş listesi için saf filtre yardımcıları.
class TodoFilter {
  const TodoFilter._();

  /// Boş/whitespace kategorileri atar, normalize anahtara göre tekilleştirir ve
  /// ilk görünen trim edilmiş orijinal kategori adını korur.
  static List<String> extractCategories(List<TodoItem> items) {
    final seen = <String>{};
    final result = <String>[];
    for (final item in items) {
      final trimmed = item.category.trim();
      if (trimmed.isEmpty) continue;
      final key = IngredientMatcher.normalize(trimmed);
      if (key.isEmpty) continue;
      if (seen.add(key)) {
        result.add(trimmed);
      }
    }
    return result;
  }

  /// Mevcut sırayı koruyarak arama (title/addedBy), kategori ve tamamlanan
  /// filtresini uygular. Eşleşmeler Türkçe-duyarlı normalize ile yapılır.
  static List<TodoItem> filterTodos(
    List<TodoItem> items, {
    String query = '',
    String? category,
    bool hideCompleted = false,
  }) {
    final normalizedQuery = IngredientMatcher.normalize(query);
    final normalizedCategory =
        category == null ? null : IngredientMatcher.normalize(category);

    final result = <TodoItem>[];
    for (final item in items) {
      if (hideCompleted && item.isDone) continue;

      if (normalizedCategory != null &&
          normalizedCategory.isNotEmpty &&
          IngredientMatcher.normalize(item.category) != normalizedCategory) {
        continue;
      }

      if (normalizedQuery.isNotEmpty) {
        final title = IngredientMatcher.normalize(item.title);
        final addedBy = IngredientMatcher.normalize(item.addedBy);
        if (!title.contains(normalizedQuery) &&
            !addedBy.contains(normalizedQuery)) {
          continue;
        }
      }

      result.add(item);
    }
    return result;
  }
}
