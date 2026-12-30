import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `user_preferences/{uid}` için tema tercihi erişimi.
class ThemeRepository {
  ThemeRepository({FirebaseFirestore? firestore}) : _firestore = firestore;

  final FirebaseFirestore? _firestore;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  /// `is_dark_mode` alanını döner; belge veya alan yoksa `null`.
  Future<bool?> getDarkMode(String uid) async {
    final doc =
        await _db.collection('user_preferences').doc(uid).get();
    if (!doc.exists) return null;
    final value = doc.data()?['is_dark_mode'];
    return value is bool ? value : null;
  }

  Future<void> setDarkMode(String uid, bool isDark) async {
    await _db.collection('user_preferences').doc(uid).set({
      'user_id': uid,
      'is_dark_mode': isDark,
      'last_updated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}

final themeRepositoryProvider = Provider<ThemeRepository>((ref) {
  return ThemeRepository();
});
