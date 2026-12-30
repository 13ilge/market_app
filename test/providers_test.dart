// Firebase'siz provider ve model testleri.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_app/models/todo_item.dart';
import 'package:market_app/providers/auth_provider.dart';
import 'package:market_app/providers/theme_provider.dart';
import 'package:market_app/providers/todo_provider.dart';
import 'package:market_app/providers/user_provider.dart';

ProviderContainer _container(Stream<User?> authStream) {
  final container = ProviderContainer(
    overrides: [
      authStateChangesProvider.overrideWith((ref) => authStream),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('currentCommunityIdProvider', () {
    test('oturumsuzken null döner', () async {
      final container = _container(Stream<User?>.value(null));
      await container.read(authStateChangesProvider.future);

      expect(container.read(currentCommunityIdProvider), isNull);
    });

    test('auth yüklenirken null döner', () {
      final container = _container(Stream<User?>.empty());

      expect(container.read(currentCommunityIdProvider), isNull);
    });
  });

  test('todoStreamProvider oturumsuzken Firestore olmadan boş liste yayınlar',
      () async {
    final container = _container(Stream<User?>.value(null));
    await container.read(authStateChangesProvider.future);

    expect(await container.read(todoStreamProvider.future), isEmpty);
  });

  test('themeProvider oturumsuzken light döner ve toggleTheme dark yapar',
      () async {
    final container = _container(Stream<User?>.value(null));
    await container.read(authStateChangesProvider.future);

    expect(container.read(themeProvider), ThemeMode.light);

    await container.read(themeProvider.notifier).toggleTheme(true);
    expect(container.read(themeProvider), ThemeMode.dark);
  });

  test('userProvider oturumsuzken yüklenmiyor ve boş döner', () async {
    final container = _container(Stream<User?>.value(null));
    await container.read(authStateChangesProvider.future);

    final state = container.read(userProvider);
    expect(state.isLoading, isFalse);
    expect(state.name, isNull);
    expect(state.photoUrl, isNull);
  });

  test('TodoItem fromMap/toMap dönüşümü saf ve timestamp içermez', () {
    final item = TodoItem.fromMap({
      'title': 'Süt',
      'isDone': true,
      'category': 'Market',
      'communityId': 'c1',
      'addedBy': 'Ali',
    }, 'id1');

    expect(item.id, 'id1');
    expect(item.title, 'Süt');
    expect(item.isDone, isTrue);
    expect(item.category, 'Market');
    expect(item.communityId, 'c1');
    expect(item.addedBy, 'Ali');

    final map = item.toMap();
    expect(map.containsKey('timestamp'), isFalse);
    expect(map['title'], 'Süt');
    expect(map['isDone'], isTrue);
    expect(map['category'], 'Market');
    expect(map['communityId'], 'c1');
    expect(map['addedBy'], 'Ali');
  });
}
