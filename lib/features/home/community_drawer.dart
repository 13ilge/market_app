import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/auth_provider.dart';
import '../../providers/community_providers.dart';
import '../../providers/todo_provider.dart';
import '../../providers/user_provider.dart';
import '../../repositories/community_repository.dart';
import '../profile/profile_screen.dart';
import '../recipes/recipes_screen.dart';
import 'community_settings_screen.dart';
import 'home_screen.dart';

class CommunityDrawer extends ConsumerWidget {
  const CommunityDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateChangesProvider).valueOrNull;
    final userState = ref.watch(userProvider);
    final currentCommunityId = ref.watch(currentCommunityIdProvider);
    final membershipsAsync = ref.watch(myMembershipsProvider);

    final accountName = userState.name ?? user?.displayName ?? 'Profilim';
    final accountEmail = userState.email ?? user?.email ?? '';
    final photoUrl = userState.photoUrl;
    final hasPhotoUrl = photoUrl != null && photoUrl.isNotEmpty;
    final ImageProvider? imageProvider = hasPhotoUrl
        ? NetworkImage(photoUrl)
        : (userState.photoBytes != null
            ? MemoryImage(userState.photoBytes!)
            : null);
    final initialSource = accountEmail.isNotEmpty ? accountEmail : accountName;
    final initial = initialSource.isNotEmpty ? initialSource[0].toUpperCase() : 'A';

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
            child: UserAccountsDrawerHeader(
              accountName: Text(accountName),
              accountEmail: Text(accountEmail),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                backgroundImage: imageProvider,
                onBackgroundImageError: imageProvider != null
                    ? (exception, stackTrace) {
                        debugPrint(
                          'Profil fotoğrafı yüklenemedi: $exception',
                        );
                      }
                    : null,
                child: imageProvider == null
                    ? Text(
                        initial,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).primaryColor,
                        ),
                      )
                    : null,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor,
              ),
            ),
          ),

          ListTile(
            leading: const Icon(Icons.person),
            title: const Text("Kişisel Listem"),
            selected: currentCommunityId == user?.uid,
            selectedTileColor: Colors.blue.shade100,
            onTap: user == null
                ? null
                : () {
                    ref.read(currentCommunityIdProvider.notifier).state =
                        user.uid;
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
            child: membershipsAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) =>
                  const Center(child: Text("Gruplar yüklenemedi")),
              data: (memberships) {
                if (memberships.isEmpty) {
                  return const Center(
                    child: Text("Henüz bir grupta değilsin."),
                  );
                }

                return ListView.builder(
                  itemCount: memberships.length,
                  itemBuilder: (context, index) {
                    final member = memberships[index];
                    final communityId = member.communityId;
                    final communityName = member.communityName.isNotEmpty
                        ? member.communityName
                        : 'İsimsiz Grup';

                    return ListTile(
                      leading: const Icon(Icons.group),
                      title: Text(communityName),
                      selected: currentCommunityId == communityId,
                      selectedTileColor: Colors.blue.shade100,
                      onTap: () {
                        // Seçili grubu değiştir
                        ref.read(currentCommunityIdProvider.notifier).state =
                            communityId;
                        // Ana sayfada "Todo" sekmesine dön
                        ref.read(homeTabIndexProvider.notifier).state = 0;
                        Navigator.pop(context);
                      },
                      // Uzun basınca grup bilgisi / davet kodu
                      onLongPress: () =>
                          _showGroupInfo(context, ref, communityId, communityName),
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
                    onPressed: user == null
                        ? null
                        : () =>
                            _showCreateDialog(context, ref, user, userState),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.login),
                    label: const Text("Katıl"),
                    onPressed: user == null
                        ? null
                        : () =>
                            _showJoinDialog(context, ref, user, userState),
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
  void _showCreateDialog(
    BuildContext context,
    WidgetRef ref,
    User user,
    UserState userState,
  ) {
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
              final name = nameController.text.trim();
              if (name.isEmpty) return;

              final email = user.email ?? '';
              final fullName =
                  (userState.name ?? user.displayName ?? email).trim();
              final joinCode =
                  (100000 + Random().nextInt(900000)).toString();

              try {
                final community = await ref
                    .read(communityRepositoryProvider)
                    .createCommunityWithAdmin(
                      name: name,
                      joinCode: joinCode,
                      uid: user.uid,
                      email: email,
                      fullName: fullName,
                    );

                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) Navigator.pop(context);
                ref.read(currentCommunityIdProvider.notifier).state =
                    community.id;

                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content:
                        Text("Grup kuruldu! Davet Kodu: ${community.joinCode}"),
                  ),
                );
              } catch (e) {
                debugPrint('Grup oluşturma hatası: $e');
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Grup oluşturulamadı. Tekrar deneyin."),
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
  void _showJoinDialog(
    BuildContext context,
    WidgetRef ref,
    User user,
    UserState userState,
  ) {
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
              final code = codeController.text.trim();
              if (code.isEmpty) return;

              try {
                final repository = ref.read(communityRepositoryProvider);
                final community =
                    await repository.findCommunityByJoinCode(code);
                if (!context.mounted) return;

                if (community == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Kod hatalı veya grup yok.")),
                  );
                  return;
                }

                final alreadyMember = await repository.isMember(
                  communityId: community.id,
                  userId: user.uid,
                );
                if (!context.mounted) return;

                if (alreadyMember) {
                  if (ctx.mounted) Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Zaten bu gruptasın.")),
                  );
                  return;
                }

                final email = user.email ?? '';
                final fullName =
                    (userState.name ?? user.displayName ?? email).trim();
                await repository.joinCommunity(
                  community: community,
                  uid: user.uid,
                  email: email,
                  fullName: fullName,
                );

                if (ctx.mounted) Navigator.pop(ctx);
                ref.read(currentCommunityIdProvider.notifier).state =
                    community.id;

                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("${community.name} grubuna katıldın!"),
                  ),
                );
              } catch (e) {
                debugPrint('Gruba katılma hatası: $e');
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Gruba katılırken hata oluştu. Tekrar deneyin."),
                  ),
                );
              }
            },
            child: const Text("Katıl"),
          ),
        ],
      ),
    );
  }

  Future<void> _showGroupInfo(
    BuildContext context,
    WidgetRef ref,
    String groupId,
    String groupName,
  ) async {
    var code = '???';
    try {
      final community =
          await ref.read(communityRepositoryProvider).getCommunity(groupId);
      if (community != null && community.joinCode.isNotEmpty) {
        code = community.joinCode;
      }
    } catch (e) {
      debugPrint('Grup bilgisi alınamadı: $e');
    }

    if (!context.mounted) return;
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
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Kod kopyalandı!")),
              );
              Navigator.pop(ctx);
            },
            child: const Text("Kopyala"),
          ),
        ],
      ),
    );
  }
}
