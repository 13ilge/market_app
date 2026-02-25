import 'dart:math'; 
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import '../../providers/todo_provider.dart';
import 'dart:convert'; // Base64 decode için şart
import '../profile/profile_screen.dart';
import 'community_settings_screen.dart';
import '../../providers/theme_provider.dart';
import '../recipes/recipes_screen.dart';
import '../home/home_screen.dart';

class CommunityDrawer extends ConsumerWidget {
  const CommunityDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = FirebaseAuth.instance.currentUser;
    final currentCommunityId = ref.watch(currentCommunityIdProvider);

    return Drawer(
      child: Column(
        children: [
          
          GestureDetector(
            onTap: () {
              // Profil sayfasına git
              Navigator.pop(context); // Menüyü kapat
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
            child: StreamBuilder<DocumentSnapshot>(
              stream: user != null 
                  ? FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots()
                  : null,
              builder: (context, snapshot) {
                ImageProvider? imageProvider;
                
                if (snapshot.hasData && snapshot.data!.exists) {
                  final data = snapshot.data!.data() as Map<String, dynamic>?;
                  
                  
                  if (data != null && data.containsKey('photo_64')) {
                    try {
                      final String base64String = data['photo_64'];
                      if (base64String.isNotEmpty) {
                        imageProvider = MemoryImage(base64Decode(base64String));
                      }
                    } catch (e) {
                      print("Resim hatası: $e");
                    }
                  }
                }

                return UserAccountsDrawerHeader(
                  accountName: const Text("Profilim"), 
                  accountEmail: Text(user?.email ?? ""),
                  currentAccountPicture: CircleAvatar(
                    backgroundColor: Colors.white,
                    backgroundImage: imageProvider, // Resim varsa göster
                    child: imageProvider == null
                        ? Text(
                            user?.email?[0].toUpperCase() ?? "A",
                            style: TextStyle(
                              fontSize: 24, 
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).primaryColor
                            ),
                          )
                        : null,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor,
                  ),
                );
              },
            ),
          ),

          
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text("Kişisel Listem"),
            selected: currentCommunityId == user?.uid,
            selectedTileColor: Colors.blue.shade100,
            onTap: () {
              ref.read(currentCommunityIdProvider.notifier).state = user!.uid;
              Navigator.pop(context);
            },
          ),
          const Divider(),

          
          ListTile(
            leading: const Icon(Icons.restaurant, color: Colors.orange),
            title: const Text("Ne Pişirsem?"),
            subtitle: const Text("Otomatik Liste Oluştur"),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const RecipesScreen()),
              );
            },
          ),

          const Padding(
            padding: EdgeInsets.only(left: 16, top: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text("Grupların", style: TextStyle(color: Colors.grey)),
            ),
          ),

          
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('community_members')
                  .where('user_id', isEqualTo: user?.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final memberships = snapshot.data!.docs;

                if (memberships.isEmpty) {
                  return const Center(
                    child: Text("Henüz bir grupta değilsin."),
                  );
                }

                return ListView.builder(
                  itemCount: memberships.length,
                  itemBuilder: (context, index) {
                    final memberData = memberships[index].data() as Map<String, dynamic>;
                    final communityId = memberData['community_id'];
                    final communityName = memberData['community_name'] ?? 'İsimsiz Grup';
                        
                    return ListTile(
                      leading: const Icon(Icons.group),
                      title: Text(communityName),
                      selected: currentCommunityId == communityId,
                      selectedTileColor: Colors.blue.shade100,
                      onTap: () {
                        // Seçili grubu değiştir
                        ref.read(currentCommunityIdProvider.notifier).state = communityId;
                        // Ana sayfada "Todo" sekmesine dön
                        ref.read(homeTabIndexProvider.notifier).state = 0; 
                        Navigator.pop(context);
                      },
                      // Uzun basınca Katılım 
                      onLongPress: () => _showGroupInfo(context, communityId, communityName),
                      trailing: currentCommunityId == communityId
                          ? IconButton(
                              icon: const Icon(Icons.settings),
                              onPressed: () {
                                Navigator.pop(context);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CommunitySettingsScreen(
                                      communityId: communityId,
                                      communityName: communityName,
                                    ),
                                  ),
                                );
                              },
                            )
                          : null,
                    );
                  },
                );
              },
            ),
          ),

          
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text("Oluştur"),
                    onPressed: () => _showCreateDialog(context, ref, user!),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.login),
                    label: const Text("Katıl"),
                    onPressed: () => _showJoinDialog(context, ref, user!),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  

  // GRUP OLUŞTURMA
  void _showCreateDialog(BuildContext context, WidgetRef ref, User user) {
    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Yeni Grup Oluştur"),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(labelText: "Grup Adı (Örn: Evim)"),
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              if (nameController.text.isNotEmpty) {
                final userDoc = await FirebaseFirestore.instance
                    .collection('users')
                    .doc(user.uid)
                    .get();
                final userName = userDoc.data()?['full_name'] ?? user.email;

                String joinCode = (100000 + Random().nextInt(900000)).toString();

                DocumentReference groupRef = await FirebaseFirestore.instance
                    .collection('communities')
                    .add({
                      'name': nameController.text.trim(),
                      'join_code': joinCode,
                      'created_by': user.uid,
                    });

                await FirebaseFirestore.instance
                    .collection('community_members')
                    .add({
                      'user_id': user.uid,
                      'email': user.email,
                      'full_name': userName,
                      'community_id': groupRef.id,
                      'community_name': nameController.text.trim(),
                      'role': 'admin',
                    });

                if (context.mounted) {
                  Navigator.pop(ctx);
                  Navigator.pop(context);
                }

                ref.read(currentCommunityIdProvider.notifier).state = groupRef.id;

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("Grup kuruldu! Davet Kodu: $joinCode"),
                  ),
                );
              }
            },
            child: const Text("Oluştur"),
          ),
        ],
      ),
    );
  }

  // GRUBA KATILMA
  void _showJoinDialog(BuildContext context, WidgetRef ref, User user) {
    final codeController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Bir Gruba Katıl"),
        content: TextField(
          controller: codeController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: "Davet Kodu (6 Haneli)"),
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              final query = await FirebaseFirestore.instance
                  .collection('communities')
                  .where('join_code', isEqualTo: codeController.text.trim())
                  .get();

              if (query.docs.isNotEmpty) {
                final groupData = query.docs.first.data();
                final groupId = query.docs.first.id;
                final groupName = groupData['name'];

                final memberCheck = await FirebaseFirestore.instance
                    .collection('community_members')
                    .where('community_id', isEqualTo: groupId)
                    .where('user_id', isEqualTo: user.uid)
                    .get();

                if (memberCheck.docs.isEmpty) {
                  final userDoc = await FirebaseFirestore.instance
                      .collection('users')
                      .doc(user.uid)
                      .get();
                  final userName = userDoc.data()?['full_name'] ?? user.email;

                  await FirebaseFirestore.instance
                      .collection('community_members')
                      .add({
                        'user_id': user.uid,
                        'email': user.email,
                        'full_name': userName,
                        'community_id': groupId,
                        'community_name': groupName,
                        'role': 'member',
                      });

                  Navigator.pop(ctx);
                  ref.read(currentCommunityIdProvider.notifier).state = groupId;

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("$groupName grubuna katıldın!")),
                  );
                } else {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Zaten bu gruptasın.")),
                  );
                }
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Kod hatalı veya grup yok.")),
                );
              }
            },
            child: const Text("Katıl"),
          ),
        ],
      ),
    );
  }

  
  void _showGroupInfo(BuildContext context, String groupId, String groupName) async {
    final doc = await FirebaseFirestore.instance.collection('communities').doc(groupId).get();
    final code = doc.data()?['join_code'] ?? '???';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(groupName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Arkadaşlarını davet etmek için bu kodu paylaş:"),
            const SizedBox(height: 10),
            Text(
              code,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                letterSpacing: 5,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Kod kopyalandı!")));
              Navigator.pop(ctx);
            },
            child: const Text("Kopyala"),
          ),
        ],
      ),
    );
  }
}