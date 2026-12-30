// RecipesScreen widget testleri (#006) — Firebase'siz.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_app/features/recipes/recipes_screen.dart';
import 'package:market_app/models/recipe.dart';
import 'package:market_app/models/todo_item.dart';
import 'package:market_app/providers/catalog_providers.dart';
import 'package:market_app/providers/todo_provider.dart';

class _FakeTodoService extends TodoService {
  _FakeTodoService(super.ref);

  final List<List<String>> requests = [];
  AddIngredientsResult result =
      const AddIngredientsResult(added: 0, skipped: 0, failed: 0);

  @override
  Future<AddIngredientsResult> addMissingIngredients({
    required List<String> titles,
    String category = 'Market',
  }) async {
    requests.add(List.of(titles));
    final added = result.added == 0 && result.failed == 0
        ? titles.length
        : result.added;
    return AddIngredientsResult(
      added: added,
      skipped: result.skipped,
      failed: result.failed,
    );
  }
}

const _recipe = Recipe(
  id: 'r1',
  title: 'Menemen',
  description: 'Kahvaltı',
  ingredients: ['Domates', 'İRMİK', 'irmik', 'Yumurta', 'Ekmek'],
);

class _Harness {
  _Harness({
    required this.recipeStream,
    required this.todoStream,
    this.result,
  });

  final Stream<List<Recipe>> recipeStream;
  final Stream<List<TodoItem>> todoStream;
  final AddIngredientsResult? result;
  _FakeTodoService? service;

  Widget build() {
    return ProviderScope(
      overrides: [
        recipesProvider.overrideWith((ref) => recipeStream),
        todoStreamProvider.overrideWith((ref) => todoStream),
        todoServiceProvider.overrideWith((ref) {
          service = _FakeTodoService(ref);
          if (result != null) {
            service!.result = result!;
          }
          return service!;
        }),
      ],
      child: const MaterialApp(home: RecipesScreen()),
    );
  }
}

Future<void> _expandRecipe(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.tap(find.text('Menemen'));
  await tester.pumpAndSettle();
}

ElevatedButton _addButton(WidgetTester tester, String label) {
  return tester.widget<ElevatedButton>(
    find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((widget) => widget is ElevatedButton),
    ),
  );
}

void main() {
  testWidgets(
      'kart açılır; listedeki malzeme disabled, tamamlanmış ürün seçilebilir',
      (tester) async {
    final harness = _Harness(
      recipeStream: Stream.value(const [_recipe]),
      todoStream: Stream.value([
        TodoItem(
          id: 'i1',
          title: 'Domates',
          category: 'Market',
          communityId: 'u1',
        ),
        TodoItem(
          id: 'i2',
          title: 'Yumurta',
          category: 'Market',
          communityId: 'u1',
          isDone: true,
        ),
      ]),
    );

    await tester.pumpWidget(harness.build());
    await _expandRecipe(tester);

    // Recipe içi tekrar (İRMİK/irmik) tekilleştirildi.
    expect(find.byType(CheckboxListTile), findsNWidgets(4));
    expect(find.text('İRMİK'), findsOneWidget);
    expect(find.text('irmik'), findsNothing);

    // Aktif listede olan Domates: "Listede var" + disabled.
    expect(find.text('Listede var'), findsOneWidget);
    final domatesTile = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Domates'),
    );
    expect(domatesTile.value, isTrue);
    expect(domatesTile.onChanged, isNull);

    // Tamamlanmış Yumurta: listede var sayılmaz, seçilebilir.
    final yumurtaTile = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Yumurta'),
    );
    expect(yumurtaTile.value, isTrue);
    expect(yumurtaTile.onChanged, isNotNull);

    // Eksikler: İRMİK, Yumurta, Ekmek -> 3 seçili.
    expect(find.text('Seçilenleri Listeye Ekle (3)'), findsOneWidget);
  });

  testWidgets('tik kaldırma sayacı düşürür; 0 olunca buton pasifleşir',
      (tester) async {
    final harness = _Harness(
      recipeStream: Stream.value(const [_recipe]),
      todoStream: Stream.value([
        TodoItem(
          id: 'i1',
          title: 'Domates',
          category: 'Market',
          communityId: 'u1',
        ),
      ]),
    );

    await tester.pumpWidget(harness.build());
    await _expandRecipe(tester);

    // Domates aktif listede; eksikler: İRMİK, Yumurta, Ekmek -> 3 seçili.
    expect(find.text('Seçilenleri Listeye Ekle (3)'), findsOneWidget);

    await tester.tap(find.widgetWithText(CheckboxListTile, 'İRMİK'));
    await tester.pump();
    expect(find.text('Seçilenleri Listeye Ekle (2)'), findsOneWidget);

    // Temizle: tüm eksikler seçimden çıkar.
    await tester.tap(find.text('Temizle'));
    await tester.pump();
    expect(find.text('Seçilenleri Listeye Ekle (0)'), findsOneWidget);
    expect(_addButton(tester, 'Seçilenleri Listeye Ekle (0)').onPressed, isNull);

    // Tümünü seç: eksikler tekrar seçilir.
    await tester.tap(find.text('Tümünü seç'));
    await tester.pump();
    expect(find.text('Seçilenleri Listeye Ekle (3)'), findsOneWidget);
    expect(_addButton(tester, 'Seçilenleri Listeye Ekle (3)').onPressed, isNotNull);
  });

  testWidgets('ekleme yalnızca seçili eksikleri gönderir ve SnackBar gösterir',
      (tester) async {
    final harness = _Harness(
      recipeStream: Stream.value(const [_recipe]),
      todoStream: Stream.value([
        TodoItem(
          id: 'i1',
          title: 'Domates',
          category: 'Market',
          communityId: 'u1',
        ),
      ]),
    );

    await tester.pumpWidget(harness.build());
    await _expandRecipe(tester);

    // Domates aktif; eksikler İRMİK, Yumurta, Ekmek. Yumurta tikini kaldır.
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Yumurta'));
    await tester.pump();
    expect(find.text('Seçilenleri Listeye Ekle (2)'), findsOneWidget);

    await tester.tap(find.text('Seçilenleri Listeye Ekle (2)'));
    await tester.pumpAndSettle();

    expect(harness.service!.requests, [
      ['İRMİK', 'Ekmek'],
    ]);
    expect(find.text('2 malzeme eklendi.'), findsOneWidget);
  });

  testWidgets('kısmi hata sonucu kullanıcıya net raporlanır', (tester) async {
    final harness = _Harness(
      recipeStream: Stream.value(const [_recipe]),
      todoStream: Stream.value(const []),
      result: const AddIngredientsResult(added: 1, skipped: 0, failed: 2),
    );
    await tester.pumpWidget(harness.build());
    await _expandRecipe(tester);

    await tester.tap(find.text('Seçilenleri Listeye Ekle (4)'));
    await tester.pumpAndSettle();

    expect(
      find.text('1 malzeme eklendi, 2 malzeme eklenemedi. Tekrar deneyin.'),
      findsOneWidget,
    );
  });

  testWidgets('tüm malzemeler listedeyse buton "Tüm malzemeler listede" olur',
      (tester) async {
    final harness = _Harness(
      recipeStream: Stream.value(const [_recipe]),
      todoStream: Stream.value([
        TodoItem(
          id: 'i1',
          title: 'Domates',
          category: 'Market',
          communityId: 'u1',
        ),
        TodoItem(
          id: 'i2',
          title: 'İrmik',
          category: 'Market',
          communityId: 'u1',
        ),
        TodoItem(
          id: 'i3',
          title: 'Yumurta',
          category: 'Market',
          communityId: 'u1',
        ),
        TodoItem(
          id: 'i4',
          title: 'Ekmek',
          category: 'Market',
          communityId: 'u1',
        ),
      ]),
    );

    await tester.pumpWidget(harness.build());
    await _expandRecipe(tester);

    expect(find.text('Tüm malzemeler listede'), findsOneWidget);
    expect(_addButton(tester, 'Tüm malzemeler listede').onPressed, isNull);
    expect(find.text('Listede var'), findsNWidgets(4));
  });

  testWidgets('todo akışı hatalıysa kart uyarır ve ekleme kilitlenir',
      (tester) async {
    final harness = _Harness(
      recipeStream: Stream.value(const [_recipe]),
      todoStream: Stream.error(StateError('liste yüklenemedi')),
    );

    await tester.pumpWidget(harness.build());
    await _expandRecipe(tester);

    expect(
      find.text('Liste bilgisi alınamadı. Malzemeler şu an eklenemiyor.'),
      findsOneWidget,
    );
    expect(find.text('Liste bilgisi alınamadı'), findsOneWidget);
    expect(_addButton(tester, 'Liste bilgisi alınamadı').onPressed, isNull);
  });
}
