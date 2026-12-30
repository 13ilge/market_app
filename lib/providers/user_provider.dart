import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_provider.dart';

// Kullanıcı verisini tutacak model
class UserState {
  final String? name;
  final String? photoUrl;
  final bool isLoading;

  UserState({this.name, this.photoUrl, this.isLoading = false});
}

// Provider Tanımı
final userProvider = StateNotifierProvider<UserNotifier, UserState>((ref) {
  final uid = ref.watch(
    authStateChangesProvider.select((asyncUser) => asyncUser.valueOrNull?.uid),
  );
  final user =
      uid == null ? null : ref.read(authStateChangesProvider).valueOrNull;
  return UserNotifier(user);
});

class UserNotifier extends StateNotifier<UserState> {
  UserNotifier(this._user) : super(UserState(isLoading: _user != null)) {
    if (_user != null) {
      _loadUserData();
    }
  }

  final User? _user;

  Future<void> _loadUserData() async {
    final user = _user;
    if (user == null) return;
    try {
      // Firestore'da 'users' koleksiyonunda kullanıcı verisi olduğunu varsayıyoruz
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!mounted) return;

      if (doc.exists) {
        final data = doc.data()!;
        state = UserState(
          name: data['full_name'] ??
              data['name'] ??
              user.displayName ??
              'İsimsiz Kullanıcı',
          photoUrl: data['photoUrl'] ?? user.photoURL, // Varsa fotoğraf URL'i
          isLoading: false,
        );
      } else {
        // Doküman yoksa Auth'dan gelen temel bilgiyi göster
        state = UserState(
          name: user.displayName ?? 'Misafir',
          isLoading: false,
        );
      }
    } catch (e) {
      if (!mounted) return;
      state = UserState(isLoading: false);
      debugPrint('Kullanıcı verisi yüklenemedi: $e');
    }
  }

  // Profil Fotoğrafı Güncellendiğinde Çağırılacak Fonksiyon
  Future<void> updateProfilePhoto(String url) async {
    final user = _user;
    state = UserState(name: state.name, photoUrl: url, isLoading: false);
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        {'photoUrl': url},
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('Profil fotoğrafı güncellenemedi: $e');
    }
  }
}
