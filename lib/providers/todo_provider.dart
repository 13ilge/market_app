import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/todo_item.dart';
import '../repositories/todo_repository.dart';
import '../repositories/user_repository.dart';
import '../utils/ingredient_matcher.dart';
import 'auth_provider.dart';
import 'user_provider.dart';

final currentCommunityIdProvider = StateProvider<String?>((ref) {
  return ref.watch(
    authStateChangesProvider.select((asyncUser) => asyncUser.valueOrNull?.uid),
  );
});

final todoStreamProvider = StreamProvider<List<TodoItem>>((ref) {
  final communityId = ref.watch(currentCommunityIdProvider);

  // Oturum yokken veya auth yüklenirken Firestore'a sorgu gitmesin.
  if (communityId == null) {
    return Stream.value(const <TodoItem>[]);
  }

  return ref.watch(todoRepositoryProvider).watchItems(communityId);
});

/// `addMissingIngredients` sonucu: eklendi / zaten listedeydi / eklenemedi.
class AddIngredientsResult {
  const AddIngredientsResult({
    required this.added,
    required this.skipped,
    required this.failed,
  });

  final int added;
  final int skipped;
  final int failed;

  int get total => added + skipped + failed;
}

// İŞLEMLER SERVİSİ
class TodoService {
  final Ref ref;

  TodoService(this.ref);

  /// Oturum yoksa `null`; testlerde `authStateChangesProvider` override edilerek
  /// Firebase başlatmadan kullanılabilir.
  User? _resolveCurrentUser() {
    final authValue = ref.read(authStateChangesProvider).valueOrNull;
    if (authValue != null) return authValue;
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  Future<String> _resolveUserName(User user) async {
    String? userName = ref.read(userProvider).name;
    if (userName == null || userName.trim().isEmpty) {
      try {
        final profile =
            await ref.read(userRepositoryProvider).getUser(user.uid);
        userName = profile?.displayName ?? user.email;
      } catch (e) {
        userName = user.email;
      }
    }
    return userName ?? 'Anonim';
  }

  Future<void> _writeTodoItem({
    required String title,
    required String category,
    required String userId,
    required String communityId,
    required String userName,
  }) async {
    final newItem = TodoItem(
      id: '',
      title: title,
      category: category,
      communityId: communityId,
      addedBy: userName,
    );

    final todoRepository = ref.read(todoRepositoryProvider);
    await todoRepository.addItem(newItem);

    final isPersonalList =
        (communityId == userId) || (communityId == 'personal');
    if (!isPersonalList) {
      await todoRepository.addActivityLog(
        communityId: communityId,
        userId: userId,
        userName: userName,
        itemTitle: title,
      );
    }
  }

  Future<void> addTodo(String title, String category) async {
    final currentUser = _resolveCurrentUser();
    if (currentUser == null) {
      throw StateError('Oturum bulunamadı.');
    }

    final userId = currentUser.uid;
    final communityId = ref.read(currentCommunityIdProvider) ?? userId;
    final resolvedName = await _resolveUserName(currentUser);

    await _writeTodoItem(
      title: title,
      category: category,
      userId: userId,
      communityId: communityId,
      userName: resolvedName,
    );
  }

  /// Tarif malzemelerinden yalnızca aktif listede (`isDone == false`) olmayanları
  /// ekler. İlk yazım hatasında döngüyü keser, kalanları `failed` sayar.
  Future<AddIngredientsResult> addMissingIngredients({
    required List<String> titles,
    String category = 'Market',
  }) async {
    final currentUser = _resolveCurrentUser();
    if (currentUser == null) {
      throw StateError('Oturum bulunamadı.');
    }

    final candidates = IngredientMatcher.uniqueIngredients(titles);
    if (candidates.isEmpty) {
      return const AddIngredientsResult(added: 0, skipped: 0, failed: 0);
    }

    final userId = currentUser.uid;
    final communityId = ref.read(currentCommunityIdProvider) ?? userId;
    final todoRepository = ref.read(todoRepositoryProvider);

    // Önce canlı akış değerini kullan; yoksa tek seferlik çek (max 5 sn).
    // Hata/timeout durumunda körlemesine ekleme yapmadan hatayı yukarı fırlat.
    List<TodoItem> currentItems;
    final streamValue = ref.read(todoStreamProvider).valueOrNull;
    if (streamValue != null) {
      currentItems = streamValue;
    } else {
      currentItems = await todoRepository
          .watchItems(communityId)
          .first
          .timeout(const Duration(seconds: 5));
    }

    final activeKeys = currentItems
        .where((item) => !item.isDone)
        .map((item) => IngredientMatcher.normalize(item.title))
        .toSet();

    final missing = <String>[];
    for (final candidate in candidates) {
      if (!activeKeys.contains(IngredientMatcher.normalize(candidate))) {
        missing.add(candidate);
      }
    }
    final skipped = candidates.length - missing.length;

    if (missing.isEmpty) {
      return AddIngredientsResult(added: 0, skipped: skipped, failed: 0);
    }

    // Kullanıcı adını döngüden önce bir kez çöz (N kez getUser okumasını önler).
    final resolvedName = await _resolveUserName(currentUser);

    var added = 0;
    var failed = 0;
    for (var i = 0; i < missing.length; i++) {
      try {
        await _writeTodoItem(
          title: missing[i],
          category: category,
          userId: userId,
          communityId: communityId,
          userName: resolvedName,
        );
        added++;
      } catch (e) {
        debugPrint('Malzeme eklenemedi (${missing[i]}): $e');
        failed = missing.length - i;
        break;
      }
    }

    return AddIngredientsResult(added: added, skipped: skipped, failed: failed);
  }

  /// Yalnızca tamamlanmış (`isDone == true`) ürünleri batch ile siler.
  /// `activity_logs` yazılmaz; hata yutulmaz. Silinen sayıyı döner.
  Future<int> clearCompleted() async {
    final currentUser = _resolveCurrentUser();
    if (currentUser == null) {
      throw StateError('Oturum bulunamadı.');
    }

    final userId = currentUser.uid;
    final communityId = ref.read(currentCommunityIdProvider) ?? userId;
    final todoRepository = ref.read(todoRepositoryProvider);

    // Yalnızca AsyncData güncel kabul edilir; loading/error (veya topluluk
    // geçişindeki bayat veri) durumunda tek seferlik taze okuma yapılır.
    final streamAsync = ref.read(todoStreamProvider);
    List<TodoItem> currentItems;
    if (streamAsync is AsyncData<List<TodoItem>>) {
      currentItems = streamAsync.value;
    } else {
      currentItems = await todoRepository
          .watchItems(communityId)
          .first
          .timeout(const Duration(seconds: 5));
    }

    final completedIds = <String>{};
    for (final item in currentItems) {
      if (item.isDone && item.id.isNotEmpty) {
        completedIds.add(item.id);
      }
    }

    if (completedIds.isEmpty) return 0;
    await todoRepository.deleteItems(completedIds.toList());
    return completedIds.length;
  }

  Future<void> toggleStatus(String id, bool currentStatus) async {
    await ref.read(todoRepositoryProvider).setItemDone(id, !currentStatus);
  }

  Future<void> deleteTodo(String id) async {
    await ref.read(todoRepositoryProvider).deleteItem(id);
  }
}

final todoServiceProvider = Provider((ref) => TodoService(ref));
