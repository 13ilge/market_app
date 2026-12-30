import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/user_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isUploading = false;

  // --- RESMİ SEÇ VE BASE64 OLARAK KAYDET ---
  Future<void> _pickAndSaveBase64(ImageSource source) async {
    final authUser = ref.read(authStateChangesProvider).valueOrNull;
    if (authUser == null) return;

    final picker = ImagePicker();
    // ÖNEMLİ: Firestore 1MB limitine takılmamak için kaliteyi düşük tutuyoruz
    final XFile? pickedFile = await picker.pickImage(
      source: source,
      imageQuality: 50, // Kalite %50
      maxWidth: 600, // Genişlik en fazla 600px
    );

    if (pickedFile != null) {
      setState(() => _isUploading = true);

      try {
        // 1. Resmi byte dizisine çevir
        final bytes = await File(pickedFile.path).readAsBytes();

        // 2. Byte'ları Base64 String'e çevir
        final base64Image = base64Encode(bytes);

        // 3. Repository üzerinden kullanıcı belgesine merge ile kaydet
        await ref
            .read(userProvider.notifier)
            .saveProfilePhoto64(photo64: base64Image);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Profil fotoğrafı güncellendi! ✅")),
          );
        }
      } catch (e) {
        debugPrint('Profil fotoğrafı kaydedilemedi: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Hata: Resim çok büyük olabilir."),
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isUploading = false);
        }
      }
    }
  }

  void _showImageSourceActionSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Fotoğraf Çek'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickAndSaveBase64(ImageSource.camera);
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Galeriden Seç'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickAndSaveBase64(ImageSource.gallery);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final userState = ref.watch(userProvider);
    final themeMode = ref.watch(themeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final imageProvider = userState.photoBytes != null
        ? MemoryImage(userState.photoBytes!)
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text("Profilim")),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Column(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 60,
                      backgroundColor: Colors.grey.shade300,
                      backgroundImage: imageProvider,
                      child: _isUploading
                          ? const CircularProgressIndicator()
                          : (imageProvider == null)
                              ? const Icon(Icons.person, size: 60, color: Colors.grey)
                              : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: InkWell(
                        onTap: _isUploading
                            ? null
                            : () => _showImageSourceActionSheet(context),
                        borderRadius: BorderRadius.circular(30),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Theme.of(context).primaryColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              width: 3,
                            ),
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 15),

                Text(
                  userState.name ?? "Kullanıcı",
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).textTheme.bodyLarge?.color,
                      ),
                ),
                Text(
                  userState.email ?? "email@yok.com",
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey,
                      ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),
          const Divider(),

          // Ayarlar ve Switch
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              "Uygulama Ayarları",
              style: TextStyle(
                color: Theme.of(context).primaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: SwitchListTile(
              title: const Text("Karanlık Mod 🌙"),
              value: isDark,
              onChanged: (val) {
                ref.read(themeProvider.notifier).toggleTheme(val);
              },
              secondary: Icon(
                isDark ? Icons.dark_mode : Icons.light_mode,
                color: isDark ? Colors.purpleAccent : Colors.orange,
              ),
            ),
          ),

          const SizedBox(height: 20),

          Card(
            elevation: 0,
            color: Colors.red.withValues(alpha: 0.1),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text(
                "Çıkış Yap",
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
              ),
              onTap: () async {
                await FirebaseAuth.instance.signOut();
                if (!context.mounted) return;
                Navigator.of(context).pop();
              },
            ),
          ),
        ],
      ),
    );
  }
}
