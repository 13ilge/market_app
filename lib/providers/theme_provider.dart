import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeMode>((ref) {
  return ThemeNotifier();
});

class ThemeNotifier extends StateNotifier<ThemeMode> {
  // DÜZELTME: Başlangıçta varsayılan olarak LIGHT (Aydınlık) modda başlasın.
  ThemeNotifier({bool autoLoad = true}) : super(ThemeMode.light) {
    if (autoLoad) {
      _loadThemeFromFirestore();
    }
  }

  Future<void> _loadThemeFromFirestore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('user_preferences')
            .doc(user.uid)
            .get();

        if (doc.exists && doc.data()!.containsKey('is_dark_mode')) {
          final isDark = doc.data()!['is_dark_mode'] as bool;
          state = isDark ? ThemeMode.dark : ThemeMode.light;
        }
      } catch (e) {
        
        debugPrint("Tema yüklenirken hata: $e");
      }
    }
  }

  Future<void> toggleTheme(bool isDark) async {
    state = isDark ? ThemeMode.dark : ThemeMode.light;
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance
          .collection('user_preferences')
          .doc(user.uid)
          .set({
        'user_id': user.uid,
        'is_dark_mode': isDark,
        'last_updated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }
}