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

  /// Profil fotoğrafını Storage URL'siyle kaydeder ve legacy `photo_64`
  /// alanını aynı atomik yazımda siler; mevcut `full_name` bilgisini gölgelemez.
  Future<void> savePhotoUrl({
    required String uid,
    required String photoUrl,
    String? email,
    String? displayName,
  }) async {
    final data = <String, dynamic>{
      'photoUrl': photoUrl,
      'photo_64': FieldValue.delete(),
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

  /// `photoUrl` zaten doluysa legacy `photo_64` alanını yalnızca temizler.
  Future<void> clearLegacyPhoto64(String uid) async {
    await _db.collection('users').doc(uid).set(
      {'photo_64': FieldValue.delete()},
      SetOptions(merge: true),
    );
  }
}

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository();
});
