import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/todo_item.dart';
import 'auth_provider.dart';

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

  return FirebaseFirestore.instance
      .collection('items')
      .where('communityId', isEqualTo: communityId)
      .orderBy('timestamp', descending: true)
      .snapshots()
      .map((snapshot) {
        return snapshot.docs.map((doc) {
          return TodoItem.fromMap(doc.data(), doc.id);
        }).toList();
      });
});

// İŞLEMLER SERVİSİ
class TodoService {
  final Ref ref;

  TodoService(this.ref);

  Future<void> addTodo(String title, String category) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final communityId =
        ref.read(currentCommunityIdProvider) ?? currentUser.uid;
    final userId = currentUser.uid;
    String userName = "Biri";

    try {
      final userDoc =
          await FirebaseFirestore.instance.collection('users').doc(userId).get();
      userName = userDoc.data()?['full_name'] ?? currentUser.email ?? "Anonim";
    } catch (e) {
      userName = currentUser.email ?? "Anonim";
    }

    final newItem = TodoItem(
      id: '',
      title: title,
      category: category,
      communityId: communityId,
      addedBy: userName,
    );
    await FirebaseFirestore.instance.collection('items').add({
      ...newItem.toMap(),
      'timestamp': FieldValue.serverTimestamp(),
    });

    bool isPersonalList =
        (communityId == userId) || (communityId == 'personal');

    if (!isPersonalList) {
      await FirebaseFirestore.instance.collection('activity_logs').add({
        'community_id': communityId,
        'user_id': userId,
        'user_name': userName,
        'action': 'add',
        'item_title': title,
        'timestamp': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> toggleStatus(String id, bool currentStatus) async {
    await FirebaseFirestore.instance.collection('items').doc(id).update({
      'isDone': !currentStatus,
    });
  }

  Future<void> deleteTodo(String id) async {
    await FirebaseFirestore.instance.collection('items').doc(id).delete();
  }
}

final todoServiceProvider = Provider((ref) => TodoService(ref));
