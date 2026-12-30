import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/auth_provider.dart';
import '../../providers/community_providers.dart';
import '../../providers/todo_provider.dart';
import '../../repositories/community_repository.dart';

class CommunitySettingsScreen extends ConsumerWidget {
  final String communityId;
  final String communityName;
  final bool isPersonal;

  const CommunitySettingsScreen({
    super.key,
    required this.communityId,
    required this.communityName,
    this.isPersonal = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (isPersonal) {
      return Scaffold(
        appBar: AppBar(title: const Text("Kişisel Liste Ayarları")),
        body: const Center(child: Text("Kişisel listenizi silemezsiniz.")),
      );
    }

    final currentUser = ref.watch(authStateChangesProvider).valueOrNull;
    final communityAsync = ref.watch(communityProvider(communityId));
    final membersAsync = ref.watch(communityMembersProvider(communityId));

    return Scaffold(
      appBar: AppBar(title: Text("$communityName Ayarları")),
      body: communityAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            const Center(child: Text("Topluluk yüklenemedi")),
        data: (community) {
          if (community == null) {
            return const Center(child: Text("Topluluk bulunamadı"));
          }

          final currentUid = currentUser?.uid;
          final isAdmin = currentUid != null && community.createdBy == currentUid;
          final joinCode =
              community.joinCode.isNotEmpty ? community.joinCode : '—';

          return Column(
            children: [
              Card(
                margin: const EdgeInsets.all(16),
                child: ListTile(
                  title: const Text("Davet Kodu"),
                  subtitle: Text(
                    joinCode,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.copy),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: joinCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Kopyalandı")),
                      );
                    },
                  ),
                ),
              ),

              const Divider(),
              const Padding(
                padding: EdgeInsets.all(8.0),
                child: Text(
                  "Üyeler",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),

              // 2. ÜYE LİSTESİ
              Expanded(
                child: membersAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, stackTrace) =>
                      const Center(child: Text("Üyeler yüklenemedi")),
                  data: (members) {
                    if (members.isEmpty) {
                      return const Center(child: Text("Henüz üye yok."));
                    }

                    return ListView.builder(
                      itemCount: members.length,
                      itemBuilder: (context, index) {
                        final member = members[index];
                        final memberName = member.displayName;
                        final initial = memberName.isNotEmpty
                            ? memberName[0].toUpperCase()
                            : '?';

                        return ListTile(
                          leading: CircleAvatar(child: Text(initial)),
                          title: Text(memberName),
                          subtitle: Text(
                            member.role == 'admin' ? "Yönetici" : "Üye",
                          ),
                          trailing: (isAdmin && member.userId != currentUid)
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.remove_circle,
                                    color: Colors.red,
                                  ),
                                  onPressed: () => _kickMember(
                                    context,
                                    ref,
                                    member.docId,
                                  ),
                                )
                              : null,
                        );
                      },
                    );
                  },
                ),
              ),

              // AKSİYON BUTONLARI
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: isAdmin
                    ? ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.delete_forever),
                        label: const Text("Topluluğu Sil"),
                        onPressed: () => _deleteCommunity(context, ref),
                      )
                    : currentUser != null
                        ? OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                            ),
                            icon: const Icon(Icons.exit_to_app),
                            label: const Text("Topluluktan Ayrıl"),
                            onPressed: () => _leaveCommunity(
                              context,
                              ref,
                              currentUser.uid,
                            ),
                          )
                        : const SizedBox.shrink(),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _kickMember(
    BuildContext context,
    WidgetRef ref,
    String docId,
  ) async {
    try {
      await ref.read(communityRepositoryProvider).kickMember(docId);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Üye çıkarıldı.")),
      );
    } catch (e) {
      debugPrint('Üye çıkarılamadı: $e');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Üye çıkarılamadı. Tekrar deneyin.")),
      );
    }
  }

  Future<void> _leaveCommunity(
    BuildContext context,
    WidgetRef ref,
    String uid,
  ) async {
    try {
      await ref.read(communityRepositoryProvider).leaveCommunity(
            communityId: communityId,
            userId: uid,
          );

      // Kişisel listeye dön
      ref.read(currentCommunityIdProvider.notifier).state = uid;
      if (!context.mounted) return;

      Navigator.of(context).popUntil((route) => route.isFirst);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Topluluktan ayrıldınız.")),
      );
    } catch (e) {
      debugPrint('Topluluktan ayrılamadı: $e');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Topluluktan ayrılırken hata oluştu. Tekrar deneyin."),
        ),
      );
    }
  }

  Future<void> _deleteCommunity(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Emin misin?"),
        content: const Text(
          "Bu topluluğu ve tüm listeyi kalıcı olarak silecek.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("İptal"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("SİL"),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      // Silme sırası repository içinde: items -> community_members -> communities
      await ref.read(communityRepositoryProvider).deleteCommunity(communityId);

      final uid = ref.read(authStateChangesProvider).valueOrNull?.uid;
      if (uid != null) {
        ref.read(currentCommunityIdProvider.notifier).state = uid;
      }

      if (!context.mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Topluluk silindi.")),
      );
    } catch (e) {
      debugPrint('Topluluk silinemedi: $e');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Topluluk silinirken hata oluştu. Tekrar deneyin."),
        ),
      );
    }
  }
}
