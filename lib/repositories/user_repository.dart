import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_profile.dart';

/// `users/{uid}` koleksiyonu için tek veri erişim noktası.
class UserRepository {
  UserRepository({FirebaseFirestore? firestore}) : _firestore = firestore;

  final FirebaseFirestore? _firestore;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  Stream<UserProfile?> watchUser(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data();
      return data == null ? null : UserProfile.fromMap(data);
    });
  }

  Future<UserProfile?> getUser(String uid) async {
    final snapshot = await _db.collection('users').doc(uid).get();
    if (!snapshot.exists) return null;
    final data = snapshot.data();
    return data == null ? null : UserProfile.fromMap(data);
  }

  Future<void> createUserProfile({
    required String uid,
    required String fullName,
    required String email,
  }) async {
    await _db.collection('users').doc(uid).set({
      'full_name': fullName,
      'email': email,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  /// Yalnızca `photo_64`, `last_updated` ve null olmayan `email`/`name`
  /// alanlarını merge eder; mevcut `full_name` bilgisini gölgelemez.
  Future<void> saveProfilePhoto64({
    required String uid,
    required String photo64,
    String? email,
    String? displayName,
  }) async {
    final data = <String, dynamic>{
      'photo_64': photo64,
      'last_updated': FieldValue.serverTimestamp(),
    };
    if (email != null && email.isNotEmpty) {
      data['email'] = email;
    }
    if (displayName != null && displayName.isNotEmpty) {
      data['name'] = displayName;
    }
    await _db.collection('users').doc(uid).set(data, SetOptions(merge: true));
  }

  Future<void> updatePhotoUrl(String uid, String url) async {
    await _db
        .collection('users')
        .doc(uid)
        .set({'photoUrl': url}, SetOptions(merge: true));
  }
}

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository();
});
