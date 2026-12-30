// TodoService + IngredientMatcher Firebase'siz servis testleri (#006).

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_app/models/todo_item.dart';
import 'package:market_app/models/user_profile.dart';
import 'package:market_app/providers/auth_provider.dart';
import 'package:market_app/providers/todo_provider.dart';
import 'package:market_app/repositories/todo_repository.dart';
import 'package:market_app/repositories/user_repository.dart';

class _FakeUser implements User {
  _FakeUser(this.uid, {this.displayName = 'Ali'});

  @override
  final String uid;

  @override
  String? get email => 'ali@example.com';

  @override
  final String? displayName;

  @override
  String? get photoURL => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUserRepository extends UserRepository {
  _FakeUserRepository({this.profile});

  final UserProfile? profile;
  int getUserCalls = 0;

  @override
  Stream<UserProfile?> watchUser(String uid) => Stream.value(profile);

  @override
  Future<UserProfile?> getUser(String uid) async {
    getUserCalls++;
    return profile;
  }
}

class _FakeTodoRepository extends TodoRepository {
  _FakeTodoRepository({
    this.items = const [],
    this.failOnAddIndex,
    this.failDeleteItems = false,
  });

  final List<TodoItem> items;
  final int? failOnAddIndex;
  final bool failDeleteItems;
  final List<TodoItem> addedItems = [];
  final List<Map<String, String>> activityLogs = [];
  final List<String> deletedIds = [];
  int deleteItemsCalls = 0;
  int watchCalls = 0;

  @override
  Stream<List<TodoItem>> watchItems(String communityId) {
    watchCalls++;
    return Stream.value(items);
  }

  @override
  Future<void> addItem(TodoItem item) async {
    if (failOnAddIndex != null && addedItems.length >= failOnAddIndex!) {
      throw Exception('firestore write failed');
    }
    addedItems.add(item);
  }

  @override
  Future<void> addActivityLog({
    required String communityId,
    required String userId,
    required String userName,
    required String itemTitle,
  }) async {
    activityLogs.add({
      'community_id': communityId,
      'user_id': userId,
      'user_name': userName,
      'item_title': itemTitle,
    });
  }

  @override
  Future<void> deleteItems(List<String> ids) async {
    deleteItemsCalls++;
    if (failDeleteItems) {
      throw Exception('firestore delete failed');
    }
    deletedIds.addAll(ids);
  }
}

ProviderContainer _container({
  required _FakeTodoRepository todoRepository,
  _FakeUserRepository? userRepository,
  Stream<User?>? authStream,
  String? communityId,
}) {
  final overrides = [
    authStateChangesProvider
        .overrideWith((ref) => authStream ?? Stream<User?>.value(_FakeUser('u1'))),
    todoRepositoryProvider.overrideWithValue(todoRepository),
    userRepositoryProvider
        .overrideWithValue(userRepository ?? _FakeUserRepository()),
  ];
  if (communityId != null) {
    overrides.add(currentCommunityIdProvider.overrideWith((ref) => communityId));
  }
  return ProviderContainer(overrides: overrides);
}

void main() {
  test('yalnızca aktif listede olmayan tekil malzemeleri ekler (Türkçe dedup)',
      () async {
    final todoRepository = _FakeTodoRepository(items: [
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
    ]);
    final userRepository = _FakeUserRepository();
    final container = _container(
      todoRepository: todoRepository,
      userRepository: userRepository,
    );
    addTearDown(container.dispose);
    await container.read(authStateChangesProvider.future);

    final result = await container.read(todoServiceProvider).addMissingIngredients(
      titles: [
        ' domates ',
        'DOMATES',
        'İRMİK',
        'irmik',
        'Yumurta',
        '  ',
        'Ekmek',
      ],
    );

    // Domates aktif listede (skip); Yumurta tamamlanmış (tekrar eklenebilir).
    expect(result.added, 3);
    expect(result.skipped, 1);
    expect(result.failed, 0);
    expect(todoRepository.addedItems.map((e) => e.title).toList(),
        ['İRMİK', 'Yumurta', 'Ekmek']);
    expect(todoRepository.addedItems.every((e) => e.addedBy == 'Ali'), isTrue);
    expect(todoRepository.addedItems.every((e) => e.communityId == 'u1'), isTrue);
    // Kişisel liste: activity_logs yazılmaz.
    expect(todoRepository.activityLogs, isEmpty);
    // userProvider adı zaten var: getUser çağrılmadı.
    expect(userRepository.getUserCalls, 0);
    // Stream değeri henüz yokken tek seferlik fallback okuma yapılmış olabilir.
    expect(todoRepository.watchCalls, greaterThanOrEqualTo(1));
  });

  test('grup listesinde tek getUser okuması ve her eklenen için activity_log',
      () async {
    final todoRepository = _FakeTodoRepository(items: const []);
    final userRepository =
        _FakeUserRepository(profile: const UserProfile(fullName: 'Ali Veli'));
    final container = _container(
      todoRepository: todoRepository,
      userRepository: userRepository,
      authStream: Stream<User?>.value(_FakeUser('u1', displayName: null)),
      communityId: 'c1',
    );
    addTearDown(container.dispose);
    await container.read(authStateChangesProvider.future);

    final result = await container.read(todoServiceProvider).addMissingIngredients(
      titles: ['Süt', 'Ekmek', 'Yoğurt'],
    );

    expect(result.added, 3);
    expect(result.failed, 0);
    expect(userRepository.getUserCalls, 1);
    expect(todoRepository.addedItems.every((e) => e.communityId == 'c1'), isTrue);
    expect(todoRepository.activityLogs, hasLength(3));
    expect(todoRepository.activityLogs.first['community_id'], 'c1');
    expect(todoRepository.activityLogs.first['user_id'], 'u1');
    expect(todoRepository.activityLogs.first['user_name'], 'Ali Veli');
    expect(todoRepository.activityLogs.map((e) => e['item_title']).toList(),
        ['Süt', 'Ekmek', 'Yoğurt']);
  });

  test('ilk yazım hatasında döngü kesilir, kalanlar failed sayılır', () async {
    final todoRepository = _FakeTodoRepository(failOnAddIndex: 1);
    final container = _container(
      todoRepository: todoRepository,
      communityId: 'c1',
    );
    addTearDown(container.dispose);
    await container.read(authStateChangesProvider.future);

    final result = await container.read(todoServiceProvider).addMissingIngredients(
      titles: ['Süt', 'Ekmek', 'Yoğurt'],
    );

    expect(result.added, 1);
    expect(result.failed, 2);
    expect(result.skipped, 0);
    expect(todoRepository.addedItems.map((e) => e.title).toList(), ['Süt']);
    expect(todoRepository.activityLogs, hasLength(1));
  });

  test('oturum yoksa sessizce 0 dönmez, StateError fırlatır', () async {
    final todoRepository = _FakeTodoRepository();
    final container = _container(
      todoRepository: todoRepository,
      authStream: Stream<User?>.value(null),
    );
    addTearDown(container.dispose);
    await container.read(authStateChangesProvider.future);

    await expectLater(
      container.read(todoServiceProvider).addMissingIngredients(titles: ['Süt']),
      throwsA(isA<StateError>()),
    );
    expect(todoRepository.addedItems, isEmpty);
  });

  test('tüm malzemeler listedeyse hiç yazım yapılmaz', () async {
    final todoRepository = _FakeTodoRepository(items: [
      TodoItem(
        id: 'i1',
        title: 'Süt',
        category: 'Market',
        communityId: 'u1',
      ),
      TodoItem(
        id: 'i2',
        title: 'Ekmek',
        category: 'Market',
        communityId: 'u1',
      ),
    ]);
    final container = _container(todoRepository: todoRepository);
    addTearDown(container.dispose);
    await container.read(authStateChangesProvider.future);

    final result =
        await container.read(todoServiceProvider).addMissingIngredients(
      titles: ['SÜT', 'ekmek'],
    );

    expect(result.added, 0);
    expect(result.skipped, 2);
    expect(result.failed, 0);
    expect(todoRepository.addedItems, isEmpty);
  });

  group('clearCompleted', () {
    test('yalnızca tamamlananları siler, activity_logs yazmaz', () async {
      final todoRepository = _FakeTodoRepository(items: [
        TodoItem(
          id: 'd1',
          title: 'Süt',
          category: 'Market',
          communityId: 'u1',
          isDone: true,
        ),
        TodoItem(
          id: 'a1',
          title: 'Ekmek',
          category: 'Market',
          communityId: 'u1',
        ),
        TodoItem(
          id: 'd2',
          title: 'Yoğurt',
          category: 'Market',
          communityId: 'u1',
          isDone: true,
        ),
        TodoItem(
          id: '',
          title: 'Boş ID',
          category: 'Market',
          communityId: 'u1',
          isDone: true,
        ),
      ]);
      final container = _container(todoRepository: todoRepository);
      addTearDown(container.dispose);
      await container.read(authStateChangesProvider.future);

      final count =
          await container.read(todoServiceProvider).clearCompleted();

      expect(count, 2);
      expect(todoRepository.deletedIds.toSet(), {'d1', 'd2'});
      expect(todoRepository.deleteItemsCalls, 1);
      expect(todoRepository.activityLogs, isEmpty);
      expect(todoRepository.watchCalls, greaterThanOrEqualTo(1));
    });

    test('tamamlanan yoksa 0 döner ve repository çağrılmaz', () async {
      final todoRepository = _FakeTodoRepository(items: [
        TodoItem(
          id: 'a1',
          title: 'Ekmek',
          category: 'Market',
          communityId: 'u1',
        ),
      ]);
      final container = _container(todoRepository: todoRepository);
      addTearDown(container.dispose);
      await container.read(authStateChangesProvider.future);

      final count =
          await container.read(todoServiceProvider).clearCompleted();

      expect(count, 0);
      expect(todoRepository.deleteItemsCalls, 0);
      expect(todoRepository.deletedIds, isEmpty);
    });

    test('repository hatası yutulmaz', () async {
      final todoRepository = _FakeTodoRepository(
        items: [
          TodoItem(
            id: 'd1',
            title: 'Süt',
            category: 'Market',
            communityId: 'u1',
            isDone: true,
          ),
        ],
        failDeleteItems: true,
      );
      final container = _container(todoRepository: todoRepository);
      addTearDown(container.dispose);
      await container.read(authStateChangesProvider.future);

      await expectLater(
        container.read(todoServiceProvider).clearCompleted(),
        throwsA(isA<Exception>()),
      );
    });

    test('oturum yoksa StateError fırlatır', () async {
      final todoRepository = _FakeTodoRepository(items: [
        TodoItem(
          id: 'd1',
          title: 'Süt',
          category: 'Market',
          communityId: 'u1',
          isDone: true,
        ),
      ]);
      final container = _container(
        todoRepository: todoRepository,
        authStream: Stream<User?>.value(null),
      );
      addTearDown(container.dispose);
      await container.read(authStateChangesProvider.future);

      await expectLater(
        container.read(todoServiceProvider).clearCompleted(),
        throwsA(isA<StateError>()),
      );
      expect(todoRepository.deleteItemsCalls, 0);
    });
  });
}
