import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/theme_repository.dart';
import 'auth_provider.dart';

final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeMode>((ref) {
  final uid = ref.watch(
    authStateChangesProvider.select((asyncUser) => asyncUser.valueOrNull?.uid),
  );
  return ThemeNotifier(uid, repository: ref.read(themeRepositoryProvider));
});

class ThemeNotifier extends StateNotifier<ThemeMode> {
  // Başlangıçta varsayılan olarak LIGHT (Aydınlık) modda başlasın.
  ThemeNotifier(
    this._uid, {
    bool autoLoad = true,
    ThemeRepository? repository,
  })  : _repository = repository ?? ThemeRepository(),
        super(ThemeMode.light) {
    if (autoLoad && _uid != null) {
      _loadThemeFromFirestore();
    }
  }

  final String? _uid;
  final ThemeRepository _repository;

  Future<void> _loadThemeFromFirestore() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final isDark = await _repository.getDarkMode(uid);

      // Çıkış/kullanıcı değişiminde dispose edilmiş notifier'a yazma.
      if (!mounted) return;

      if (isDark != null) {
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
      await _repository.setDarkMode(uid, isDark);
    } catch (e) {
      debugPrint("Tema kaydedilirken hata: $e");
    }
  }
}
