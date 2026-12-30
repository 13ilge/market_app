import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_profile.dart';
import '../repositories/user_repository.dart';
import 'auth_provider.dart';

// Kullanıcı verisini tutacak model
class UserState {
  final String? name;
  final String? email;
  final String? photoUrl;
  final String? photo64;
  final Uint8List? photoBytes;
  final bool isLoading;

  UserState({
    this.name,
    this.email,
    this.photoUrl,
    this.photo64,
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
  return UserNotifier(user, ref.read(userRepositoryProvider));
});

class UserNotifier extends StateNotifier<UserState> {
  UserNotifier(this._user, this._repository)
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
  StreamSubscription<UserProfile?>? _subscription;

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

    final photo64 = profile.photo64;
    Uint8List? photoBytes;
    if (photo64 != null && photo64.isNotEmpty) {
      try {
        photoBytes = base64Decode(photo64);
      } catch (e) {
        debugPrint('Profil fotoğrafı çözümlenemedi: $e');
      }
    }

    state = UserState(
      name: profile.displayName ?? user?.displayName ?? 'İsimsiz Kullanıcı',
      email: profile.email ?? user?.email,
      photoUrl: profile.photoUrl ?? user?.photoURL,
      photo64: photo64,
      photoBytes: photoBytes,
      isLoading: false,
    );
  }

  Future<void> saveProfilePhoto64({required String photo64}) async {
    final user = _user;
    if (user == null) return;
    await _repository.saveProfilePhoto64(
      uid: user.uid,
      photo64: photo64,
      email: user.email,
      displayName: state.name ?? user.displayName,
    );
  }

  // Profil Fotoğrafı URL'i güncellendiğinde çağrılır.
  Future<void> updateProfilePhoto(String url) async {
    final user = _user;
    state = UserState(
      name: state.name,
      email: state.email,
      photoUrl: url,
      photo64: state.photo64,
      photoBytes: state.photoBytes,
      isLoading: false,
    );
    if (user == null) return;
    try {
      await _repository.updatePhotoUrl(user.uid, url);
    } catch (e) {
      debugPrint('Profil fotoğrafı URL güncellenemedi: $e');
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
