import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// Kullanıcı verisini tutacak model
class UserState {
  final String? name;
  final String? photoUrl;
  final bool isLoading;

  UserState({this.name, this.photoUrl, this.isLoading = true});
}

// Provider Tanımı
final userProvider = StateNotifierProvider<UserNotifier, UserState>((ref) {
  return UserNotifier();
});

class UserNotifier extends StateNotifier<UserState> {
  UserNotifier() : super(UserState()) {
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        // Firestore'da 'users' koleksiyonunda kullanıcı verisi olduğunu varsayıyoruz
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();

        if (doc.exists) {
          final data = doc.data()!;
          state = UserState(
            name: data['name'] ?? user.displayName ?? 'İsimsiz Kullanıcı',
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
        state = UserState(isLoading: false);
      }
    }
  }

  // Profil Fotoğrafı Güncellendiğinde Çağırılacak Fonksiyon
  Future<void> updateProfilePhoto(String url) async {
    state = UserState(name: state.name, photoUrl: url, isLoading: false);
    // Burada Firestore güncelleme kodu da olmalı
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update(
        {'photoUrl': url},
      );
    }
  }
}
