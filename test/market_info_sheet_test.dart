// MarketInfoSheet widget testleri (#007) — harita/geolocator/Firebase'siz.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_app/features/map/market_info_sheet.dart';
import 'package:market_app/models/market.dart';
import 'package:market_app/models/todo_item.dart';
import 'package:market_app/providers/todo_provider.dart';

const _market = Market(
  id: 'm1',
  name: 'A101',
  lat: 38.32835,
  lng: 38.29320,
);

Widget _buildSheet({
  double? distanceMeters,
  required Stream<List<TodoItem>> todoStream,
}) {
  return ProviderScope(
    overrides: [
      todoStreamProvider.overrideWith((ref) => todoStream),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: MarketInfoSheet(
          market: _market,
          distanceMeters: distanceMeters,
        ),
      ),
    ),
  );
}

TodoItem _item(String title, String category,
    {bool isDone = false, String id = 'id'}) {
  return TodoItem(
    id: id,
    title: title,
    category: category,
    communityId: 'u1',
    isDone: isDone,
  );
}

void main() {
  testWidgets('başlık, mesafe ve koordinat kopyalama satır içi geri bildirim',
      (tester) async {
    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(_buildSheet(
      distanceMeters: 420,
      todoStream: Stream.value(const []),
    ));
    await tester.pumpAndSettle();

    expect(find.text('A101'), findsOneWidget);
    expect(find.text('420 m'), findsOneWidget);
    expect(find.text('38.32835, 38.29320'), findsOneWidget);
    expect(find.text('Market kategorisinde eksik ürün yok.'), findsOneWidget);

    await tester.tap(find.text('Kopyala'));
    await tester.pump();

    expect(copiedText, '38.32835, 38.29320');
    expect(find.text('Kopyalandı'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('km gösterimi ve konum yok mesajı', (tester) async {
    await tester.pumpWidget(_buildSheet(
      distanceMeters: 1550,
      todoStream: Stream.value(const []),
    ));
    await tester.pumpAndSettle();
    expect(find.text('1,6 km'), findsOneWidget);

    await tester.pumpWidget(_buildSheet(
      distanceMeters: null,
      todoStream: Stream.value(const []),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Konum bilgisi yok'), findsOneWidget);
  });

  testWidgets('eksik Market ürünleri normalize kategoriyle filtrelenir',
      (tester) async {
    await tester.pumpWidget(_buildSheet(
      distanceMeters: 420,
      todoStream: Stream.value([
        _item('Süt', 'Market', id: '1'),
        _item('Ekmek', ' market ', id: '2'),
        _item('Yoğurt', 'Market', isDone: true, id: '3'),
        _item('Elma', 'Manav', id: '4'),
        _item('Kalem', 'Genel', id: '5'),
      ]),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Eksik Market Ürünleri (2)'), findsOneWidget);
    expect(find.text('Süt'), findsOneWidget);
    expect(find.text('Ekmek'), findsOneWidget);
    expect(find.text('Yoğurt'), findsNothing);
    expect(find.text('Elma'), findsNothing);
    expect(find.text('Kalem'), findsNothing);
  });

  testWidgets('liste yüklenirken gösterge görünür', (tester) async {
    await tester.pumpWidget(_buildSheet(
      distanceMeters: 420,
      todoStream: Stream<List<TodoItem>>.empty(),
    ));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('liste akışı hatalıysa mesaj gösterilir', (tester) async {
    await tester.pumpWidget(_buildSheet(
      distanceMeters: 420,
      todoStream: Stream.error(StateError('liste hatası')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Liste bilgisi alınamadı.'), findsOneWidget);
  });

  testWidgets('çok sayıda eksik ürün taşmadan kaydırılabilir', (tester) async {
    final manyItems = List.generate(
      20,
      (index) => _item('Ürün $index', 'Market', id: '$index'),
    );
    await tester.pumpWidget(_buildSheet(
      distanceMeters: 420,
      todoStream: Stream.value(manyItems),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Eksik Market Ürünleri (20)'), findsOneWidget);
    expect(find.text('Ürün 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
