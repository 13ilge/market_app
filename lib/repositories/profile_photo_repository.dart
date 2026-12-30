import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Profil fotoğrafını Firebase Storage'a yükler ve indirme URL'sini döner.
class ProfilePhotoRepository {
  ProfilePhotoRepository({FirebaseStorage? storage}) : _storage = storage;

  final FirebaseStorage? _storage;
  FirebaseStorage get _storageInstance => _storage ?? FirebaseStorage.instance;

  static const int maxProfilePhotoBytes = 2 * 1024 * 1024;

  /// Magic bytes'tan MIME tespiti; bilinmeyen/JPEG varsayılanı.
  static String detectContentType(Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  Future<String> uploadProfilePhoto({
    required String uid,
    required Uint8List bytes,
  }) async {
    if (bytes.isEmpty) {
      throw ArgumentError('Profil fotoğrafı boş olamaz.');
    }
    if (bytes.length > maxProfilePhotoBytes) {
      throw Exception('Profil fotoğrafı 2 MB sınırını aşıyor.');
    }

    final contentType = detectContentType(bytes);
    // Sabit yol: her yüklemede download token yenilenir, yetim dosya birikmez.
    final ref = _storageInstance.ref().child('profile_photos/$uid/avatar.jpg');
    await ref.putData(bytes, SettableMetadata(contentType: contentType));
    return ref.getDownloadURL();
  }
}

final profilePhotoRepositoryProvider = Provider<ProfilePhotoRepository>((ref) {
  return ProfilePhotoRepository();
});
