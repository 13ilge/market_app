// TodoListView widget testleri (#008a) — Firebase'siz.

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_app/features/home/todo_list_view.dart';
import 'package:market_app/models/todo_item.dart';
import 'package:market_app/providers/auth_provider.dart';
import 'package:market_app/providers/todo_provider.dart';

class _FakeTodoService extends TodoService {
  _FakeTodoService(super.ref);

  final List<String> toggledIds = [];
  final List<bool> toggleStatuses = [];
  final List<String> deletedItemIds = [];
  int clearCalls = 0;
  int clearResult = 0;
  Object? toggleError;
  Object? deleteError;
  Object? clearError;

  @override
  Future<void> toggleStatus(String id, bool currentStatus) async {
    toggledIds.add(id);
    toggleStatuses.add(currentStatus);
    if (toggleError != null) throw toggleError!;
  }

  @override
  Future<void> deleteTodo(String id) async {
    deletedItemIds.add(id);
    if (deleteError != null) throw deleteError!;
  }

  @override
  Future<int> clearCompleted() async {
    clearCalls++;
    if (clearError != null) throw clearError!;
    return clearResult;
  }
}

class _Harness {
  _Harness({
    this.clearResult = 0,
    this.clearError,
    this.toggleError,
    this.deleteError,
  });

  final int clearResult;
  final Object? clearError;
  final Object? toggleError;
  final Object? deleteError;
  final StreamController<List<TodoItem>> controller =
      StreamController<List<TodoItem>>();
  _FakeTodoService? service;

  Widget build() {
    return ProviderScope(
      overrides: [
        authStateChangesProvider
            .overrideWith((ref) => Stream<User?>.value(null)),
        todoStreamProvider.overrideWith((ref) => controller.stream),
        todoServiceProvider.overrideWith((ref) {
          service = _FakeTodoService(ref)
            ..clearResult = clearResult
            ..clearError = clearError
            ..toggleError = toggleError
            ..deleteError = deleteError;
          return service!;
        }),
      ],
      child: const MaterialApp(home: Scaffold(body: TodoListView())),
    );
  }

  void dispose() {
    controller.close();
  }
}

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

Future<_Harness> _pump(
  WidgetTester tester,
  List<TodoItem> items, {
  int clearResult = 0,
  Object? clearError,
  Object? toggleError,
  Object? deleteError,
}) async {
  final harness = _Harness(
    clearResult: clearResult,
    clearError: clearError,
    toggleError: toggleError,
    deleteError: deleteError,
  );
  addTearDown(harness.dispose);
  harness.controller.add(items);
  await tester.pumpWidget(harness.build());
  await tester.pumpAndSettle();
  return harness;
}

void main() {
  testWidgets('boş listede arama/filtre gizli ve doğru mesaj görünür',
      (tester) async {
    await _pump(tester, const []);

    expect(find.text('Liste boş. Sağ üstten ekle!'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byType(FilterChip), findsNothing);
  });

  testWidgets('arama Türkçe-duyarlı filtreler ve temizle ikonu çalışır',
      (tester) async {
    await _pump(tester, [
      _todo('a1', 'Süt'),
      _todo('a2', 'İRMİK', category: ' market ', addedBy: 'Ayşe'),
      _todo('a3', 'Ekmek', category: 'Genel', addedBy: 'Mehmet'),
    ]);

    await tester.enterText(find.byType(TextField), 'irmik');
    await tester.pump();

    expect(find.text('İRMİK'), findsOneWidget);
    expect(find.text('Süt'), findsNothing);
    expect(find.text('Ekmek'), findsNothing);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pump();

    expect(find.text('Süt'), findsOneWidget);
    expect(find.text('Ekmek'), findsOneWidget);
    expect(find.text('İRMİK'), findsOneWidget);
  });

  testWidgets('kategori çipi filtreler; son ürün silinince filtre düşer',
      (tester) async {
    final harness = await _pump(tester, [
      _todo('a1', 'Süt', category: 'Market'),
      _todo('a2', 'Ekmek', category: 'MARKET'),
      _todo('a3', 'Elma', category: 'Manav'),
    ]);

    expect(find.widgetWithText(ChoiceChip, 'Tümü'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Market'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Manav'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Market'));
    await tester.pump();
    expect(find.text('Süt'), findsOneWidget);
    expect(find.text('Ekmek'), findsOneWidget);
    expect(find.text('Elma'), findsNothing);

    // Market kategorisindeki tüm ürünler silinince görünmeyen filtre kalmasın.
    harness.controller.add([_todo('a3', 'Elma', category: 'Manav')]);
    await tester.pumpAndSettle();

    expect(find.text('Elma'), findsOneWidget);
    expect(find.text('Süt'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Market'), findsNothing);
    final allChip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Tümü'),
    );
    expect(allChip.selected, isTrue);

    // Aynı kategoriye yeni ürün gelirse liste kendiliğinden filtreye dönmez.
    harness.controller.add([
      _todo('a3', 'Elma', category: 'Manav'),
      _todo('a4', 'Yeni Ekmek', category: 'Market'),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Elma'), findsOneWidget);
    expect(find.text('Yeni Ekmek'), findsOneWidget);
  });

  testWidgets('arama temizle ikonu kategori ve gizleme filtrelerini sıfırlamaz',
      (tester) async {
    await _pump(tester, [
      _todo('a1', 'Süt', category: 'Market'),
      _todo('a2', 'Yoğurt', category: 'Market', isDone: true),
      _todo('a3', 'Elma', category: 'Manav'),
    ]);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Market'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilterChip, 'Tamamlananları gizle'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'süt');
    await tester.pump();

    expect(find.text('Süt'), findsOneWidget);
    expect(find.text('Yoğurt'), findsNothing);
    expect(find.text('Elma'), findsNothing);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
    final marketChip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Market'),
    );
    expect(marketChip.selected, isTrue);
    final hideChip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Tamamlananları gizle'),
    );
    expect(hideChip.selected, isTrue);
    expect(find.text('Süt'), findsOneWidget);
    expect(find.text('Yoğurt'), findsNothing);
    expect(find.text('Elma'), findsNothing);
  });

  testWidgets('Tamamlananları gizle filtresi çalışır', (tester) async {
    await _pump(tester, [
      _todo('a1', 'Süt'),
      _todo('a2', 'Yoğurt', isDone: true),
    ]);

    expect(find.text('Süt'), findsOneWidget);
    expect(find.text('Yoğurt'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Tamamlananları gizle'));
    await tester.pump();
    expect(find.text('Süt'), findsOneWidget);
    expect(find.text('Yoğurt'), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, 'Tamamlananları gizle'));
    await tester.pump();
    expect(find.text('Yoğurt'), findsOneWidget);
  });

  testWidgets('boş filtre sonucunda mesaj ve Filtreleri temizle çalışır',
      (tester) async {
    await _pump(tester, [_todo('a1', 'Süt')]);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();

    expect(find.text('Filtreye uygun ürün yok.'), findsOneWidget);
    await tester.tap(find.text('Filtreleri temizle'));
    await tester.pump();

    expect(find.text('Süt'), findsOneWidget);
    expect(find.text('Filtreye uygun ürün yok.'), findsNothing);
    // Arama da temizlendi.
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('tamamlananları temizle: İptal çağrı yapmaz, onay siler',
      (tester) async {
    final harness = await _pump(
      tester,
      [
        _todo('d1', 'Süt', isDone: true),
        _todo('d2', 'Yoğurt', isDone: true),
        _todo('a1', 'Ekmek'),
      ],
      clearResult: 2,
    );

    await tester.tap(find.text('Tamamlananları Temizle'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.text('2 tamamlanan ürün kalıcı olarak silinsin mi?'),
      findsOneWidget,
    );

    await tester.tap(find.text('İptal'));
    await tester.pumpAndSettle();
    expect(harness.service?.clearCalls ?? 0, 0);

    await tester.tap(find.text('Tamamlananları Temizle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Temizle'));
    await tester.pumpAndSettle();

    expect(harness.service!.clearCalls, 1);
    expect(find.text('2 tamamlanan ürün silindi.'), findsOneWidget);
  });

  testWidgets('temizlenecek ürün yoksa ve hata varsa doğru SnackBar',
      (tester) async {
    await _pump(
      tester,
      [_todo('d1', 'Süt', isDone: true)],
      clearResult: 0,
    );

    await tester.tap(find.text('Tamamlananları Temizle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Temizle'));
    await tester.pumpAndSettle();
    expect(find.text('Silinecek tamamlanan ürün bulunamadı.'), findsOneWidget);
  });

  testWidgets('tamamlanan temizleme hatası SnackBar gösterir', (tester) async {
    await _pump(
      tester,
      [_todo('d1', 'Süt', isDone: true)],
      clearError: Exception('silme hatası'),
    );

    await tester.tap(find.text('Tamamlananları Temizle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Temizle'));
    await tester.pumpAndSettle();
    expect(
      find.text('Tamamlanan ürünler temizlenemedi. Tekrar deneyin.'),
      findsOneWidget,
    );
  });

  testWidgets('checkbox toggle ve sil ikonu servis çağrılarını yapar',
      (tester) async {
    final harness = await _pump(tester, [_todo('a1', 'Süt')]);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(harness.service!.toggledIds, ['a1']);
    expect(harness.service!.toggleStatuses, [false]);

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    expect(harness.service!.deletedItemIds, ['a1']);
  });

  testWidgets('tekil toggle hatası SnackBar gösterir', (tester) async {
    final harness = await _pump(
      tester,
      [_todo('a1', 'Süt')],
      toggleError: Exception('toggle hatası'),
    );

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('Ürün durumu güncellenemedi.'), findsOneWidget);
    expect(harness.service!.toggledIds, ['a1']);
  });

  testWidgets('tekil silme hatası SnackBar gösterir', (tester) async {
    final harness = await _pump(
      tester,
      [_todo('a1', 'Süt')],
      deleteError: Exception('delete hatası'),
    );

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    expect(find.text('Ürün silinemedi.'), findsOneWidget);
    expect(harness.service!.deletedItemIds, ['a1']);
  });
}
