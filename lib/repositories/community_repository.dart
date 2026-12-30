import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/community.dart';
import '../models/community_member.dart';

const int _deleteBatchSize = 400;

/// `communities` ve `community_members` koleksiyonları için tek veri erişimi.
class CommunityRepository {
  CommunityRepository({FirebaseFirestore? firestore}) : _firestore = firestore;

  final FirebaseFirestore? _firestore;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  Stream<List<CommunityMember>> watchMyMemberships(String uid) {
    return _db
        .collection('community_members')
        .where('user_id', isEqualTo: uid)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => CommunityMember.fromMap(doc.data(), doc.id))
            .toList());
  }

  Stream<Community?> watchCommunity(String communityId) {
    return _db
        .collection('communities')
        .doc(communityId)
        .snapshots()
        .map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data();
      return data == null ? null : Community.fromMap(data, snapshot.id);
    });
  }

  Stream<List<CommunityMember>> watchMembers(String communityId) {
    return _db
        .collection('community_members')
        .where('community_id', isEqualTo: communityId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => CommunityMember.fromMap(doc.data(), doc.id))
            .toList());
  }

  Future<Community?> findCommunityByJoinCode(String code) async {
    final query = await _db
        .collection('communities')
        .where('join_code', isEqualTo: code)
        .limit(1)
        .get();
    if (query.docs.isEmpty) return null;
    final doc = query.docs.first;
    return Community.fromMap(doc.data(), doc.id);
  }

  Future<Community?> getCommunity(String communityId) async {
    final snapshot =
        await _db.collection('communities').doc(communityId).get();
    if (!snapshot.exists) return null;
    final data = snapshot.data();
    return data == null ? null : Community.fromMap(data, snapshot.id);
  }

  Future<bool> isMember({
    required String communityId,
    required String userId,
  }) async {
    final query = await _db
        .collection('community_members')
        .where('community_id', isEqualTo: communityId)
        .where('user_id', isEqualTo: userId)
        .limit(1)
        .get();
    return query.docs.isNotEmpty;
  }

  /// Önce topluluğu oluşturur, ardından oluşturucuyu admin üye olarak ekler.
  Future<Community> createCommunityWithAdmin({
    required String name,
    required String joinCode,
    required String uid,
    required String email,
    required String fullName,
  }) async {
    final groupRef = await _db.collection('communities').add({
      'name': name,
      'join_code': joinCode,
      'created_by': uid,
    });

    await _db.collection('community_members').add({
      'user_id': uid,
      'email': email,
      'full_name': fullName,
      'community_id': groupRef.id,
      'community_name': name,
      'role': 'admin',
    });

    return Community(
      id: groupRef.id,
      name: name,
      joinCode: joinCode,
      createdBy: uid,
    );
  }

  Future<void> joinCommunity({
    required Community community,
    required String uid,
    required String email,
    required String fullName,
  }) async {
    await _db.collection('community_members').add({
      'user_id': uid,
      'email': email,
      'full_name': fullName,
      'community_id': community.id,
      'community_name': community.name,
      'role': 'member',
    });
  }

  Future<void> kickMember(String memberDocId) async {
    await _db.collection('community_members').doc(memberDocId).delete();
  }

  Future<void> leaveCommunity({
    required String communityId,
    required String userId,
  }) async {
    final query = await _db
        .collection('community_members')
        .where('community_id', isEqualTo: communityId)
        .where('user_id', isEqualTo: userId)
        .get();
    for (final doc in query.docs) {
      await doc.reference.delete();
    }
  }

  /// Silme sırası: önce `items`, sonra `community_members`, en son ve ayrı
  /// işlemde `communities/{id}`. İlk adımlar yarıda kalırsa topluluk belgesi
  /// yaşamaya devam eder ve işlem güvenle tekrar denenebilir.
  Future<void> deleteCommunity(String communityId) async {
    final items = await _db
        .collection('items')
        .where('communityId', isEqualTo: communityId)
        .get();
    await _deleteInBatches(items.docs.map((doc) => doc.reference).toList());

    final members = await _db
        .collection('community_members')
        .where('community_id', isEqualTo: communityId)
        .get();
    await _deleteInBatches(members.docs.map((doc) => doc.reference).toList());

    await _db.collection('communities').doc(communityId).delete();
  }

  Future<void> _deleteInBatches(
    List<DocumentReference<Map<String, dynamic>>> refs,
  ) async {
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

final communityRepositoryProvider = Provider<CommunityRepository>((ref) {
  return CommunityRepository();
});
