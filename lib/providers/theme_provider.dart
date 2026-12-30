import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_provider.dart';

final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeMode>((ref) {
  final uid = ref.watch(
    authStateChangesProvider.select((asyncUser) => asyncUser.valueOrNull?.uid),
  );
  return ThemeNotifier(uid);
});

class ThemeNotifier extends StateNotifier<ThemeMode> {
  // DÜZELTME: Başlangıçta varsayılan olarak LIGHT (Aydınlık) modda başlasın.
  ThemeNotifier(this._uid, {bool autoLoad = true}) : super(ThemeMode.light) {
    if (autoLoad && _uid != null) {
      _loadThemeFromFirestore();
    }
  }

  final String? _uid;

  Future<void> _loadThemeFromFirestore() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('user_preferences')
          .doc(uid)
          .get();

      // Çıkış/kullanıcı değişiminde dispose edilmiş notifier'a yazma.
      if (!mounted) return;

      final data = doc.data();
      final isDark = data?['is_dark_mode'];
      if (doc.exists && isDark is bool) {
        state = isDark ? ThemeMode.dark : ThemeMode.light;
      }
    } catch (e) {
      debugPrint("Tema yüklenirken hata: $e");
    }
  }

  Future<void> toggleTheme(bool isDark) async {
    state = isDark ? ThemeMode.dark : ThemeMode.light;
    final uid = _uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('user_preferences')
          .doc(uid)
          .set({
        'user_id': uid,
        'is_dark_mode': isDark,
        'last_updated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint("Tema kaydedilirken hata: $e");
    }
  }
}
