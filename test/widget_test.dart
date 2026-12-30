// MarketApp için Firebase'siz widget testleri.
// Auth akışı ve tema yüklemesi ProviderScope override'ları ile izole edilir.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_app/features/auth/auth_screen.dart';
import 'package:market_app/main.dart';
import 'package:market_app/providers/auth_provider.dart';
import 'package:market_app/providers/theme_provider.dart';

Widget _buildApp(Stream<User?> authStream) {
  return ProviderScope(
    overrides: [
      authStateChangesProvider.overrideWith((ref) => authStream),
      themeProvider.overrideWith((ref) => ThemeNotifier(null, autoLoad: false)),
    ],
    child: const MarketApp(),
  );
}

void main() {
  testWidgets('oturum yokken AuthScreen gösterilir', (WidgetTester tester) async {
    await tester.pumpWidget(_buildApp(Stream<User?>.value(null)));
    await tester.pumpAndSettle();

    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text("Market App'e Giriş"), findsOneWidget);
    expect(find.text('Giriş Yap'), findsOneWidget);
  });

  testWidgets('auth stream yüklenirken gösterge görünür', (WidgetTester tester) async {
    await tester.pumpWidget(_buildApp(Stream<User?>.empty()));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(AuthScreen), findsNothing);
  });

  testWidgets('auth stream hatasında AuthScreen gösterilir', (WidgetTester tester) async {
    await tester.pumpWidget(
      _buildApp(Stream<User?>.error(StateError('auth hatası'))),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AuthScreen), findsOneWidget);
  });

  testWidgets('AuthScreen kayıt moduna geçer', (WidgetTester tester) async {
    await tester.pumpWidget(_buildApp(Stream<User?>.value(null)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hesabın yok mu? Kayıt Ol'));
    await tester.pumpAndSettle();

    expect(find.text('Yeni Hesap Oluştur'), findsOneWidget);
    expect(find.text('Ad Soyad'), findsOneWidget);
  });
}
