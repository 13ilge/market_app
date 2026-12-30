import 'package:flutter_test/flutter_test.dart';
import 'package:market_app/models/todo_item.dart';
import 'package:market_app/utils/todo_filter.dart';

TodoItem _todo(
  String id,
  String title, {
  String category = 'Market',
  String addedBy = 'Ali',
  bool isDone = false,
}) {
  return TodoItem(
    id: id,
    title: title,
    category: category,
    communityId: 'u1',
    addedBy: addedBy,
    isDone: isDone,
  );
}

void main() {
  group('TodoFilter.extractCategories', () {
    test('boşları atar, normalize tekrarları birleştirir, ilk orijinali korur',
        () {
      final items = [
        _todo('1', 'Süt', category: ' Market '),
        _todo('2', 'Ekmek', category: 'MARKET'),
        _todo('3', 'Boş', category: '   '),
        _todo('4', 'İlaç', category: 'Eczane'),
      ];
      expect(TodoFilter.extractCategories(items), ['Market', 'Eczane']);
    });
  });

  group('TodoFilter.filterTodos', () {
    final items = [
      _todo('1', 'Süt', category: 'Market', addedBy: 'Ali'),
      _todo('2', 'İRMİK', category: ' market ', addedBy: 'Ayşe'),
      _todo('3', 'Elma', category: 'Manav', addedBy: 'Ali', isDone: true),
      _todo('4', 'Ekmek', category: 'Market', addedBy: 'Mehmet'),
    ];

    test('arama title ve addedBy üzerinde Türkçe-duyarlı çalışır', () {
      expect(
        TodoFilter.filterTodos(items, query: ' irmik ').map((e) => e.id),
        ['2'],
      );
      expect(
        TodoFilter.filterTodos(items, query: 'ayse').map((e) => e.id),
        isEmpty, // addedBy 'Ayşe' → 'ayşe'; 'ayse' eşleşmez
      );
      expect(
        TodoFilter.filterTodos(items, query: 'AYŞE').map((e) => e.id),
        ['2'],
      );
      expect(
        TodoFilter.filterTodos(items, query: 'mehmet').map((e) => e.id),
        ['4'],
      );
    });

    test('boş/whitespace arama filtresini kısa devre yapar', () {
      expect(
        TodoFilter.filterTodos(items, query: '   ').map((e) => e.id),
        ['1', '2', '3', '4'],
      );
    });

    test('kategori normalize eşleşir', () {
      expect(
        TodoFilter.filterTodos(items, category: 'MARKET').map((e) => e.id),
        ['1', '2', '4'],
      );
      expect(
        TodoFilter.filterTodos(items, category: ' market ').map((e) => e.id),
        ['1', '2', '4'],
      );
    });

    test('hideCompleted yalnızca tamamlanmamışları bırakır', () {
      expect(
        TodoFilter.filterTodos(items, hideCompleted: true).map((e) => e.id),
        ['1', '2', '4'],
      );
    });

    test('birleşik filtreler ve mevcut sıra korunur', () {
      expect(
        TodoFilter.filterTodos(
          items,
          query: 'e',
          category: 'Market',
          hideCompleted: true,
        ).map((e) => e.id),
        ['2', '4'],
      );
      expect(
        TodoFilter.filterTodos(items, query: 'zzz').map((e) => e.id),
        isEmpty,
      );
    });
  });
}
