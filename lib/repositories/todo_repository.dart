import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/todo_item.dart';

const int _deleteBatchSize = 400;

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

  /// Boş listeyi yok sayar; ID'leri tekilleştirip 400'lük WriteBatch
  /// parçalarıyla siler.
  Future<void> deleteItems(List<String> ids) async {
    final uniqueIds = ids.where((id) => id.isNotEmpty).toSet();
    if (uniqueIds.isEmpty) return;

    final refs = uniqueIds
        .map((id) => _db.collection('items').doc(id))
        .toList();

    for (var start = 0; start < refs.length; start += _deleteBatchSize) {
      final end = (start + _deleteBatchSize < refs.length)
          ? start + _deleteBatchSize
          : refs.length;
      final batch = _db.batch();
      for (var i = start; i < end; i++) {
        batch.delete(refs[i]);
      }
      await batch.commit();
    }
  }
}

final todoRepositoryProvider = Provider<TodoRepository>((ref) {
  return TodoRepository();
});
