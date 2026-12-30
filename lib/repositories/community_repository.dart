import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/community.dart';
import '../models/community_member.dart';

const int _deleteBatchSize = 400;

/// `communities`, `community_members` ve `join_codes` için tek veri erişimi.
class CommunityRepository {
  CommunityRepository({FirebaseFirestore? firestore}) : _firestore = firestore;

  final FirebaseFirestore? _firestore;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  /// Deterministik üyelik belge ID'si: `<communityId>_<userId>`.
  static String memberDocId(String communityId, String userId) =>
      '${communityId}_$userId';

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

  /// Davet kodunu `join_codes/{code}` üzerinden doğrudan okur; geçersiz
  /// formatta Firestore'a gitmeden `null` döner.
  Future<Community?> findCommunityByJoinCode(String code) async {
    final trimmed = code.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(trimmed)) return null;

    final snapshot = await _db.collection('join_codes').doc(trimmed).get();
    if (!snapshot.exists) return null;

    final data = snapshot.data();
    if (data == null) return null;

    final communityId =
        data['community_id'] is String ? data['community_id'] as String : '';
    if (communityId.isEmpty) return null;

    return Community(
      id: communityId,
      name: data['community_name'] is String
          ? data['community_name'] as String
          : '',
      joinCode: trimmed,
      createdBy:
          data['created_by'] is String ? data['created_by'] as String : '',
    );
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
    final snapshot = await _db
        .collection('community_members')
        .doc(memberDocId(communityId, userId))
        .get();
    return snapshot.exists;
  }

  /// Topluluk, davet kodu ve admin üyeliği tek `WriteBatch` içinde atomik yazar.
  Future<Community> createCommunityWithAdmin({
    required String name,
    required String joinCode,
    required String uid,
    required String email,
    required String fullName,
  }) async {
    final groupRef = _db.collection('communities').doc();
    final memberRef = _db
        .collection('community_members')
        .doc(memberDocId(groupRef.id, uid));
    final joinCodeRef = _db.collection('join_codes').doc(joinCode);

    final batch = _db.batch();
    batch.set(groupRef, {
      'name': name,
      'join_code': joinCode,
      'created_by': uid,
    });
    batch.set(joinCodeRef, {
      'community_id': groupRef.id,
      'community_name': name,
      'created_by': uid,
    });
    batch.set(memberRef, {
      'user_id': uid,
      'email': email,
      'full_name': fullName,
      'community_id': groupRef.id,
      'community_name': name,
      'role': 'admin',
    });
    await batch.commit();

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
    await _db
        .collection('community_members')
        .doc(memberDocId(community.id, uid))
        .set({
      'user_id': uid,
      'email': email,
      'full_name': fullName,
      'community_id': community.id,
      'community_name': community.name,
      'role': 'member',
      // Kurallar davetsiz self-join'i bu alanın topluluk join_code'u ile
      // eşleşmesiyle engeller.
      'join_code': community.joinCode,
    });
  }

  Future<void> kickMember(String memberDocId) async {
    await _db.collection('community_members').doc(memberDocId).delete();
  }

  Future<void> leaveCommunity({
    required String communityId,
    required String userId,
  }) async {
    await _db
        .collection('community_members')
        .doc(memberDocId(communityId, userId))
        .delete();
  }

  /// Silme sırası:
  /// 1) `communities/{id}` oku (join_code + created_by),
  /// 2) `items` (400'lük batch),
  /// 3) `join_codes/{join_code}` (varsa),
  /// 4) `community_members` (400'lük batch; kurucunun belgesi en sonda),
  /// 5) `communities/{id}` ayrı ve en son işlemde.
  Future<void> deleteCommunity(String communityId) async {
    final communitySnap =
        await _db.collection('communities').doc(communityId).get();
    if (!communitySnap.exists) return;

    final communityData = communitySnap.data();
    final joinCode = communityData?['join_code'] is String
        ? communityData!['join_code'] as String
        : '';
    final createdBy = communityData?['created_by'] is String
        ? communityData!['created_by'] as String
        : '';

    final items = await _db
        .collection('items')
        .where('communityId', isEqualTo: communityId)
        .get();
    await _deleteInBatches(items.docs.map((doc) => doc.reference).toList());

    if (joinCode.isNotEmpty) {
      final joinCodeRef = _db.collection('join_codes').doc(joinCode);
      final joinCodeSnap = await joinCodeRef.get();
      if (joinCodeSnap.exists) {
        await joinCodeRef.delete();
      }
    }

    final members = await _db
        .collection('community_members')
        .where('community_id', isEqualTo: communityId)
        .get();
    final memberRefs = members.docs.map((doc) => doc.reference).toList();

    // Kurucunun deterministik üyelik belgesi çoklu batch'te en sonda silinsin;
    // yarıda kalan silme tekrarında kurucu yetkisini kaybetmesin.
    if (createdBy.isNotEmpty) {
      final founderDocId = memberDocId(communityId, createdBy);
      final founderIndex =
          memberRefs.indexWhere((ref) => ref.id == founderDocId);
      if (founderIndex >= 0 && founderIndex != memberRefs.length - 1) {
        final founderRef = memberRefs.removeAt(founderIndex);
        memberRefs.add(founderRef);
      }
    }
    await _deleteInBatches(memberRefs);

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
