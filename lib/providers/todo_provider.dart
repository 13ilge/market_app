import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/todo_item.dart';

final firestore = FirebaseFirestore.instance;


final currentCommunityIdProvider = StateProvider<String>((ref) {
  // Varsayılan olarak kullanıcının kendi ID'si (Kişisel Liste) döner
  return FirebaseAuth.instance.currentUser?.uid ?? 'personal';
});


final todoStreamProvider = StreamProvider<List<TodoItem>>((ref) {
  final communityId = ref.watch(currentCommunityIdProvider);

  return firestore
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
    final currentCommunityId = ref.read(currentCommunityIdProvider);
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) return;

    String userId = currentUser.uid;
    String userName = "Biri";

    try {
      final userDoc = await firestore.collection('users').doc(userId).get();
      userName = userDoc.data()?['full_name'] ?? currentUser.email ?? "Anonim";
    } catch (e) {
      userName = currentUser.email ?? "Anonim";
    }

    final newItem = TodoItem(
      id: '',
      title: title,
      category: category,
      communityId: currentCommunityId,
      addedBy: userName,
    );
    await firestore.collection('items').add(newItem.toMap());

    bool isPersonalList =
        (currentCommunityId == userId) || (currentCommunityId == 'personal');

    if (!isPersonalList) {
      await firestore.collection('activity_logs').add({
        'community_id': currentCommunityId,
        'user_id': userId,
        'user_name': userName,
        'action': 'add',
        'item_title': title,
        'timestamp': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> toggleStatus(String id, bool currentStatus) async {
    await firestore.collection('items').doc(id).update({
      'isDone': !currentStatus,
    });
  }

  Future<void> deleteTodo(String id) async {
    await firestore.collection('items').doc(id).delete();
  }
}

final todoServiceProvider = Provider((ref) => TodoService(ref));
