import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/todo_item.dart';

/// `items` ve `activity_logs` koleksiyonları için veri erişimi.
class TodoRepository {
  TodoRepository({FirebaseFirestore? firestore}) : _firestore = firestore;

  final FirebaseFirestore? _firestore;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  Stream<List<TodoItem>> watchItems(String communityId) {
    return _db
        .collection('items')
        .where('communityId', isEqualTo: communityId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => TodoItem.fromMap(doc.data(), doc.id))
            .toList());
  }

  Future<void> addItem(TodoItem item) async {
    await _db.collection('items').add({
      ...item.toMap(),
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addActivityLog({
    required String communityId,
    required String userId,
    required String userName,
    required String itemTitle,
  }) async {
    await _db.collection('activity_logs').add({
      'community_id': communityId,
      'user_id': userId,
      'user_name': userName,
      'action': 'add',
      'item_title': itemTitle,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setItemDone(String id, bool isDone) async {
    await _db.collection('items').doc(id).update({'isDone': isDone});
  }

  Future<void> deleteItem(String id) async {
    await _db.collection('items').doc(id).delete();
  }
}

final todoRepositoryProvider = Provider<TodoRepository>((ref) {
  return TodoRepository();
});
