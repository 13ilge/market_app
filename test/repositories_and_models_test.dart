// Firebase'siz model ve repository/provider testleri (#005b-1).

import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_app/models/community.dart';
import 'package:market_app/models/community_member.dart';
import 'package:market_app/models/market.dart';
import 'package:market_app/models/recipe.dart';
import 'package:market_app/models/todo_item.dart';
import 'package:market_app/models/user_profile.dart';
import 'package:market_app/providers/auth_provider.dart';
import 'package:market_app/providers/theme_provider.dart';
import 'package:market_app/providers/todo_provider.dart';
import 'package:market_app/providers/user_provider.dart';
import 'package:market_app/repositories/community_repository.dart';
import 'package:market_app/repositories/profile_photo_repository.dart';
import 'package:market_app/repositories/theme_repository.dart';
import 'package:market_app/repositories/todo_repository.dart';
import 'package:market_app/repositories/user_repository.dart';

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  String? get email => 'ali@example.com';

  @override
  String? get displayName => 'Ali';

  @override
  String? get photoURL => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUserRepository extends UserRepository {
  _FakeUserRepository(this.stream);

  final Stream<UserProfile?> stream;
  final List<Map<String, String?>> savedPhotoUrls = [];
  final List<String> clearedLegacy = [];

  @override
  Stream<UserProfile?> watchUser(String uid) => stream;

  @override
  Future<void> savePhotoUrl({
    required String uid,
    required String photoUrl,
    String? email,
    String? displayName,
  }) async {
    savedPhotoUrls.add({
      'uid': uid,
      'photoUrl': photoUrl,
      'email': email,
      'displayName': displayName,
    });
  }

  @override
  Future<void> clearLegacyPhoto64(String uid) async {
    clearedLegacy.add(uid);
  }
}

class _FakeProfilePhotoRepository extends ProfilePhotoRepository {
  _FakeProfilePhotoRepository({
    this.url = 'https://example.com/photo.jpg',
    this.error,
  });

  final String url;
  final Object? error;
  final List<Uint8List> uploads = [];

  @override
  Future<String> uploadProfilePhoto({
    required String uid,
    required Uint8List bytes,
  }) async {
    uploads.add(bytes);
    if (error != null) throw error!;
    return url;
  }
}

class _FakeTodoRepository extends TodoRepository {
  _FakeTodoRepository(this.items);

  final List<TodoItem> items;

  @override
  Stream<List<TodoItem>> watchItems(String communityId) => Stream.value(items);
}

class _FakeThemeRepository extends ThemeRepository {
  _FakeThemeRepository({this.dark});

  bool? dark;
  bool? saved;

  @override
  Future<bool?> getDarkMode(String uid) async => dark;

  @override
  Future<void> setDarkMode(String uid, bool isDark) async {
    saved = isDark;
  }
}

void main() {
  group('modeller', () {
    test('UserProfile full_name önceliklidir, boşsa name fallback', () {
      final first = UserProfile.fromMap({
        'full_name': 'Ali Veli',
        'name': 'Ali',
        'email': 'ali@example.com',
        'photo_64': 'QUJD',
      });
      expect(first.displayName, 'Ali Veli');
      expect(first.email, 'ali@example.com');
      expect(first.photo64, 'QUJD');

      final fallback = UserProfile.fromMap({
        'full_name': '',
        'name': 'Yedek İsim',
      });
      expect(fallback.displayName, 'Yedek İsim');

      final empty = UserProfile.fromMap({});
      expect(empty.displayName, isNull);
    });

    test('Community fromMap alanlarını güvenli okur', () {
      final community = Community.fromMap({
        'name': 'Ev',
        'join_code': '123456',
        'created_by': 'u1',
      }, 'c1');

      expect(community.id, 'c1');
      expect(community.name, 'Ev');
      expect(community.joinCode, '123456');
      expect(community.createdBy, 'u1');
    });

    test('CommunityMember fromMap ve displayName fallback', () {
      final member = CommunityMember.fromMap({
        'user_id': 'u1',
        'email': 'ali@example.com',
        'full_name': '',
        'community_id': 'c1',
        'community_name': 'Ev',
        'role': 'admin',
      }, 'm1');

      expect(member.docId, 'm1');
      expect(member.userId, 'u1');
      expect(member.role, 'admin');
      expect(member.displayName, 'ali@example.com');

      final empty = CommunityMember.fromMap({}, 'm2');
      expect(empty.displayName, 'İsimsiz');
      expect(empty.role, 'member');
    });

    test('Recipe fromMap karışık/boş ingredients listesini normalize eder', () {
      final recipe = Recipe.fromMap({
        'title': 'Menemen',
        'description': 'Kahvaltı',
        'ingredients': ['Domates', 3, null],
      }, 'r1');

      expect(recipe.id, 'r1');
      expect(recipe.title, 'Menemen');
      expect(recipe.ingredients, ['Domates', '3', 'null']);

      final broken = Recipe.fromMap({'ingredients': 'domates'}, 'r2');
      expect(broken.ingredients, isEmpty);
      expect(broken.title, 'Tarif');
    });

    test('Market fromMap int ve double koordinatları double yapar', () {
      final intCoords = Market.fromMap({'name': 'A101', 'lat': 38, 'lng': 38}, 'm1');
      expect(intCoords.lat, 38.0);
      expect(intCoords.lng, 38.0);

      final doubleCoords =
          Market.fromMap({'name': 'BİM', 'lat': 38.3, 'lng': 38.2}, 'm2');
      expect(doubleCoords.lat, closeTo(38.3, 0.0001));
      expect(doubleCoords.lng, closeTo(38.2, 0.0001));

      final missing = Market.fromMap({}, 'm3');
      expect(missing.name, 'Market');
      expect(missing.lat, 0.0);
      expect(missing.lng, 0.0);
    });
  });

  group('userProvider (Storage + legacy migration)', () {
    ProviderContainer buildContainer({
      required _FakeUserRepository userRepository,
      required _FakeProfilePhotoRepository photoRepository,
    }) {
      final container = ProviderContainer(
        overrides: [
          authStateChangesProvider
              .overrideWith((ref) => Stream<User?>.value(_FakeUser('u1'))),
          userRepositoryProvider.overrideWithValue(userRepository),
          profilePhotoRepositoryProvider
              .overrideWithValue(photoRepository),
        ],
      );
      return container;
    }

    test('legacy base64 başarılı lazy migration (tek deneme) + photoUrl akışı',
        () async {
      final controller = StreamController<UserProfile?>();
      final userRepository = _FakeUserRepository(controller.stream);
      final photoRepository = _FakeProfilePhotoRepository(
        url: 'https://example.com/migrated.jpg',
      );
      final container = buildContainer(
        userRepository: userRepository,
        photoRepository: photoRepository,
      );
      final subscription = container.listen(userProvider, (_, _) {});
      addTearDown(() async {
        subscription.close();
        await controller.close();
        container.dispose();
      });

      await container.read(authStateChangesProvider.future);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(userProvider).isLoading, isTrue);

      // Legacy Base64 fallback + lazy migration tetiklenir.
      controller.add(const UserProfile(fullName: 'Ali Veli', photo64: 'QUJD'));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      var state = container.read(userProvider);
      expect(state.name, 'Ali Veli');
      expect(state.photoBytes, [65, 66, 67]);
      expect(photoRepository.uploads, hasLength(1));
      expect(userRepository.savedPhotoUrls, hasLength(1));
      expect(userRepository.savedPhotoUrls.first['photoUrl'],
          'https://example.com/migrated.jpg');

      // Aynı oturumda ikinci bir legacy yayını tekrar upload tetiklemez.
      controller.add(const UserProfile(fullName: 'Ali Veli', photo64: 'QUJD'));
      await Future<void>.delayed(Duration.zero);
      expect(photoRepository.uploads, hasLength(1));

      // photoUrl gelince fotoğraf NetworkImage'a geçer, legacy bytes temizlenir.
      controller.add(const UserProfile(
        fullName: 'Ali Veli',
        photoUrl: 'https://example.com/migrated.jpg',
      ));
      await Future<void>.delayed(Duration.zero);
      state = container.read(userProvider);
      expect(state.photoUrl, 'https://example.com/migrated.jpg');
      expect(state.photoBytes, isNull);
    });

    test('bozuk legacy base64 çökertmez, upload yapmaz ve oturumda tekrar denemez',
        () async {
      final controller = StreamController<UserProfile?>();
      final userRepository = _FakeUserRepository(controller.stream);
      final photoRepository = _FakeProfilePhotoRepository();
      final container = buildContainer(
        userRepository: userRepository,
        photoRepository: photoRepository,
      );
      final subscription = container.listen(userProvider, (_, _) {});
      addTearDown(() async {
        subscription.close();
        await controller.close();
        container.dispose();
      });

      await container.read(authStateChangesProvider.future);
      await Future<void>.delayed(Duration.zero);

      controller.add(const UserProfile(photo64: '!!!bozuk'));
      await Future<void>.delayed(Duration.zero);
      var state = container.read(userProvider);
      expect(state.photoBytes, isNull);
      expect(photoRepository.uploads, isEmpty);

      // Guard: aynı oturumda geçerli legacy gelse de tekrar denenmez.
      controller.add(const UserProfile(photo64: 'QUJD'));
      await Future<void>.delayed(Duration.zero);
      state = container.read(userProvider);
      expect(state.photoBytes, [65, 66, 67]);
      expect(photoRepository.uploads, isEmpty);
    });

    test('photoUrl varken sadece legacy photo_64 temizlenir (upload yok)',
        () async {
      final controller = StreamController<UserProfile?>();
      final userRepository = _FakeUserRepository(controller.stream);
      final photoRepository = _FakeProfilePhotoRepository();
      final container = buildContainer(
        userRepository: userRepository,
        photoRepository: photoRepository,
      );
      final subscription = container.listen(userProvider, (_, _) {});
      addTearDown(() async {
        subscription.close();
        await controller.close();
        container.dispose();
      });

      await container.read(authStateChangesProvider.future);
      await Future<void>.delayed(Duration.zero);

      controller.add(const UserProfile(
        fullName: 'Ali Veli',
        photoUrl: 'https://example.com/existing.jpg',
        photo64: 'QUJD',
      ));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      final state = container.read(userProvider);
      expect(state.photoUrl, 'https://example.com/existing.jpg');
      expect(state.photoBytes, isNull);
      expect(photoRepository.uploads, isEmpty);
      expect(userRepository.clearedLegacy, ['u1']);

      // Tekrar aynı yayın gelirse clear tekrar çağrılmaz.
      controller.add(const UserProfile(
        fullName: 'Ali Veli',
        photoUrl: 'https://example.com/existing.jpg',
        photo64: 'QUJD',
      ));
      await Future<void>.delayed(Duration.zero);
      expect(userRepository.clearedLegacy, ['u1']);
    });

    test('uploadProfilePhoto Storage URL kaydeder ve hatayı UI\'a fırlatır',
        () async {
      final controller = StreamController<UserProfile?>();
      final userRepository = _FakeUserRepository(controller.stream);
      final photoRepository = _FakeProfilePhotoRepository(
        url: 'https://example.com/new.jpg',
      );
      final container = buildContainer(
        userRepository: userRepository,
        photoRepository: photoRepository,
      );
      final subscription = container.listen(userProvider, (_, _) {});
      addTearDown(() async {
        subscription.close();
        await controller.close();
        container.dispose();
      });

      await container.read(authStateChangesProvider.future);
      await Future<void>.delayed(Duration.zero);
      controller.add(const UserProfile(fullName: 'Ali Veli'));
      await Future<void>.delayed(Duration.zero);

      await container
          .read(userProvider.notifier)
          .uploadProfilePhoto(Uint8List.fromList([1, 2, 3]));
      expect(photoRepository.uploads, hasLength(1));
      expect(userRepository.savedPhotoUrls, hasLength(1));
      expect(userRepository.savedPhotoUrls.first['photoUrl'],
          'https://example.com/new.jpg');
      final state = container.read(userProvider);
      expect(state.photoUrl, 'https://example.com/new.jpg');
      expect(state.photoBytes, isNull);

      // Hata fırlatan repository hatayı yutmaz.
      final failingController = StreamController<UserProfile?>();
      final failingRepo = _FakeProfilePhotoRepository(error: Exception('ağ'));
      final failingContainer = buildContainer(
        userRepository: _FakeUserRepository(failingController.stream),
        photoRepository: failingRepo,
      );
      final failingSub = failingContainer.listen(userProvider, (_, _) {});
      addTearDown(() async {
        failingSub.close();
        await failingController.close();
        failingContainer.dispose();
      });
      await failingContainer.read(authStateChangesProvider.future);
      await Future<void>.delayed(Duration.zero);
      await expectLater(
        failingContainer
            .read(userProvider.notifier)
            .uploadProfilePhoto(Uint8List.fromList([1])),
        throwsA(isA<Exception>()),
      );
    });
  });

  test('ProfilePhotoRepository.detectContentType PNG/WebP/JPEG ayırır', () {
    final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    final webp = Uint8List.fromList([
      0x52, 0x49, 0x46, 0x46, 0x00, 0x00, 0x00, 0x00,
      0x57, 0x45, 0x42, 0x50,
    ]);
    expect(ProfilePhotoRepository.detectContentType(png), 'image/png');
    expect(ProfilePhotoRepository.detectContentType(webp), 'image/webp');
    expect(ProfilePhotoRepository.detectContentType(Uint8List.fromList([0xFF, 0xD8])),
        'image/jpeg');
  });

  test('CommunityRepository.memberDocId deterministik ID üretir', () {
    expect(CommunityRepository.memberDocId('c1', 'u1'), 'c1_u1');
    expect(CommunityRepository.memberDocId('abc', 'xyz'), 'abc_xyz');
  });

  test('todoStreamProvider fake TodoRepository akışını kullanır', () async {
    final container = ProviderContainer(
      overrides: [
        authStateChangesProvider
            .overrideWith((ref) => Stream<User?>.value(_FakeUser('u1'))),
        todoRepositoryProvider.overrideWithValue(
          _FakeTodoRepository([
            TodoItem(
              id: 'i1',
              title: 'Süt',
              category: 'Market',
              communityId: 'u1',
            ),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authStateChangesProvider.future);
    final items = await container.read(todoStreamProvider.future);
    expect(items, hasLength(1));
    expect(items.first.title, 'Süt');
  });

  test('themeProvider repository üzerinden yükler ve kaydeder', () async {
    final repository = _FakeThemeRepository(dark: true);
    final container = ProviderContainer(
      overrides: [
        authStateChangesProvider
            .overrideWith((ref) => Stream<User?>.value(_FakeUser('u1'))),
        themeRepositoryProvider.overrideWithValue(repository),
      ],
    );
    final subscription = container.listen(themeProvider, (_, _) {});
    addTearDown(() async {
      subscription.close();
      container.dispose();
    });

    await container.read(authStateChangesProvider.future);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(themeProvider), ThemeMode.dark);

    await container.read(themeProvider.notifier).toggleTheme(false);
    expect(container.read(themeProvider), ThemeMode.light);
    expect(repository.saved, isFalse);
  });
}
