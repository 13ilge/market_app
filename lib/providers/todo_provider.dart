import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/todo_item.dart';
import '../repositories/todo_repository.dart';
import '../repositories/user_repository.dart';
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

// İŞLEMLER SERVİSİ
class TodoService {
  final Ref ref;

  TodoService(this.ref);

  Future<void> addTodo(String title, String category) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final userId = currentUser.uid;
    final communityId = ref.read(currentCommunityIdProvider) ?? userId;

    String? userName = ref.read(userProvider).name;
    if (userName == null || userName.trim().isEmpty) {
      final profile = await ref.read(userRepositoryProvider).getUser(userId);
      userName = profile?.displayName ?? currentUser.email;
    }
    final resolvedName = userName ?? 'Anonim';

    final newItem = TodoItem(
      id: '',
      title: title,
      category: category,
      communityId: communityId,
      addedBy: resolvedName,
    );

    final todoRepository = ref.read(todoRepositoryProvider);
    await todoRepository.addItem(newItem);

    final isPersonalList =
        (communityId == userId) || (communityId == 'personal');
    if (!isPersonalList) {
      await todoRepository.addActivityLog(
        communityId: communityId,
        userId: userId,
        userName: resolvedName,
        itemTitle: title,
      );
    }
  }

  Future<void> toggleStatus(String id, bool currentStatus) async {
    await ref.read(todoRepositoryProvider).setItemDone(id, !currentStatus);
  }

  Future<void> deleteTodo(String id) async {
    await ref.read(todoRepositoryProvider).deleteItem(id);
  }
}

final todoServiceProvider = Provider((ref) => TodoService(ref));
