import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_profile.dart';
import '../repositories/profile_photo_repository.dart';
import '../repositories/user_repository.dart';
import 'auth_provider.dart';

// Kullanıcı verisini tutacak model
class UserState {
  final String? name;
  final String? email;
  final String? photoUrl;
  final Uint8List? photoBytes;
  final bool isLoading;

  UserState({
    this.name,
    this.email,
    this.photoUrl,
    this.photoBytes,
    this.isLoading = false,
  });
}

// Provider Tanımı — `users/{uid}` için tek canlı veri kaynağı.
final userProvider = StateNotifierProvider<UserNotifier, UserState>((ref) {
  final uid = ref.watch(
    authStateChangesProvider.select((asyncUser) => asyncUser.valueOrNull?.uid),
  );
  final user =
      uid == null ? null : ref.read(authStateChangesProvider).valueOrNull;
  return UserNotifier(
    user,
    ref.read(userRepositoryProvider),
    ref.read(profilePhotoRepositoryProvider),
  );
});

class UserNotifier extends StateNotifier<UserState> {
  UserNotifier(this._user, this._repository, this._photoRepository)
      : super(UserState(isLoading: _user != null)) {
    final user = _user;
    if (user != null) {
      state = UserState(
        name: user.displayName,
        email: user.email,
        photoUrl: user.photoURL,
        isLoading: true,
      );
      _subscription = _repository.watchUser(user.uid).listen(
        _applyProfile,
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Kullanıcı akışı hatası: $error');
          if (!mounted) return;
          state = UserState(
            name: user.displayName ?? 'Misafir',
            email: user.email,
            photoUrl: user.photoURL,
            isLoading: false,
          );
        },
      );
    }
  }

  final User? _user;
  final UserRepository _repository;
  final ProfilePhotoRepository _photoRepository;
  StreamSubscription<UserProfile?>? _subscription;
  bool _migrationAttempted = false;
  bool _legacyClearAttempted = false;

  void _applyProfile(UserProfile? profile) {
    if (!mounted) return;
    final user = _user;
    if (profile == null) {
      state = UserState(
        name: user?.displayName ?? 'Misafir',
        email: user?.email,
        photoUrl: user?.photoURL,
        isLoading: false,
      );
      return;
    }

    final profilePhotoUrl = profile.photoUrl;
    final hasPhotoUrl =
        profilePhotoUrl != null && profilePhotoUrl.isNotEmpty;
    final legacy64 = profile.photo64;
    final hasLegacy = legacy64 != null && legacy64.isNotEmpty;

    Uint8List? photoBytes;

    // Legacy Base64 yalnızca Firestore'da photoUrl boşken fallback olarak decode
    // edilir; photoUrl gelince photoBytes temizlenir.
    if (!hasPhotoUrl && hasLegacy) {
      try {
        photoBytes = base64Decode(legacy64);
      } catch (e) {
        debugPrint('Legacy profil fotoğrafı çözümlenemedi: $e');
      }

      if (!_migrationAttempted) {
        _migrationAttempted = true;
        if (photoBytes != null) {
          unawaited(_migrateLegacyPhoto(photoBytes));
        }
      }
    } else if (hasPhotoUrl && hasLegacy) {
      // photoUrl zaten var: upload yapmadan yalnızca legacy alanı temizle.
      if (!_legacyClearAttempted) {
        _legacyClearAttempted = true;
        unawaited(_clearLegacyPhoto64());
      }
    }

    final fallbackAuthPhotoUrl = user?.photoURL;
    state = UserState(
      name: profile.displayName ?? user?.displayName ?? 'İsimsiz Kullanıcı',
      email: profile.email ?? user?.email,
      photoUrl: hasPhotoUrl
          ? profilePhotoUrl
          : (fallbackAuthPhotoUrl != null && fallbackAuthPhotoUrl.isNotEmpty
              ? fallbackAuthPhotoUrl
              : null),
      photoBytes: photoBytes,
      isLoading: false,
    );
  }

  Future<void> _migrateLegacyPhoto(Uint8List bytes) async {
    final user = _user;
    if (user == null) return;
    try {
      final url = await _photoRepository.uploadProfilePhoto(
        uid: user.uid,
        bytes: bytes,
      );
      if (!mounted) return;
      await _repository.savePhotoUrl(
        uid: user.uid,
        photoUrl: url,
        email: user.email,
        displayName: state.name ?? user.displayName,
      );
    } catch (e) {
      debugPrint('Legacy profil fotoğrafı taşınamadı: $e');
    }
  }

  Future<void> _clearLegacyPhoto64() async {
    final user = _user;
    if (user == null) return;
    try {
      await _repository.clearLegacyPhoto64(user.uid);
    } catch (e) {
      debugPrint('Legacy photo_64 temizlenemedi: $e');
    }
  }

  /// Seçilen fotoğrafı Storage'a yükler, `photoUrl` olarak kaydeder ve legacy
  /// `photo_64` alanını temizler. Hata UI'a fırlatılır.
  Future<void> uploadProfilePhoto(Uint8List bytes) async {
    final user = _user;
    if (user == null) return;
    final url = await _photoRepository.uploadProfilePhoto(
      uid: user.uid,
      bytes: bytes,
    );
    await _repository.savePhotoUrl(
      uid: user.uid,
      photoUrl: url,
      email: user.email,
      displayName: state.name ?? user.displayName,
    );
    if (!mounted) return;
    state = UserState(
      name: state.name,
      email: state.email,
      photoUrl: url,
      photoBytes: null,
      isLoading: false,
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
