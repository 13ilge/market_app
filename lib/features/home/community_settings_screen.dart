import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/todo_provider.dart'; // currentCommunityIdProvider'a erişmek için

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

    final currentUser = FirebaseAuth.instance.currentUser!;

    return Scaffold(
      appBar: AppBar(title: Text("$communityName Ayarları")),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('communities')
            .doc(communityId)
            .snapshots(), 
        builder: (context, communitySnapshot) {
          if (!communitySnapshot.hasData)
            return const Center(child: CircularProgressIndicator());

          final communityData =
              communitySnapshot.data!.data() as Map<String, dynamic>?;
          if (communityData == null)
            return const Center(child: Text("Topluluk bulunamadı"));

          final createdBy = communityData['created_by'];
          final joinCode = communityData['join_code'];
          final isAdmin = createdBy == currentUser.uid;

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
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('community_members')
                      .where('community_id', isEqualTo: communityId)
                      .snapshots(),
                  builder: (context, membersSnapshot) {
                    if (!membersSnapshot.hasData)
                      return const Center(child: CircularProgressIndicator());

                    final members = membersSnapshot.data!.docs;

                    return ListView.builder(
                      itemCount: members.length,
                      itemBuilder: (context, index) {
                        final memberData =
                            members[index].data() as Map<String, dynamic>;
                        final memberUid = memberData['user_id'];
                        final memberRole = memberData['role'];
                        final memberDocId = members[index].id;
                        final memberName =
                            memberData['full_name'] ??
                            memberData['email'] ??
                            "İsimsiz";

                        
                        final memberEmail = memberData['email'] ?? "Üye";

                        return ListTile(
                          leading: CircleAvatar(
                            child: Text(memberName[0].toUpperCase()),
                          ), // Baş harfi göster
                          title: Text(memberName), // ARTIK İSİM YAZIYOR
                          subtitle: Text(
                            memberRole == 'admin' ? "Yönetici" : "Üye",
                          ),
                          trailing: (isAdmin && memberUid != currentUser.uid)
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.remove_circle,
                                    color: Colors.red,
                                  ),
                                  onPressed: () =>
                                      _kickMember(context, memberDocId),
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
                    : OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                        icon: const Icon(Icons.exit_to_app),
                        label: const Text("Topluluktan Ayrıl"),
                        onPressed: () =>
                            _leaveCommunity(context, ref, currentUser.uid),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  

  Future<void> _kickMember(BuildContext context, String docId) async {
    await FirebaseFirestore.instance
        .collection('community_members')
        .doc(docId)
        .delete();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Üye çıkarıldı.")));
  }

  Future<void> _leaveCommunity(
    BuildContext context,
    WidgetRef ref,
    String uid,
  ) async {
    // Üyelik kaydını bul ve sil
    final query = await FirebaseFirestore.instance
        .collection('community_members')
        .where('community_id', isEqualTo: communityId)
        .where('user_id', isEqualTo: uid)
        .get();

    for (var doc in query.docs) {
      await doc.reference.delete();
    }

    // Kişisel listeye dön
    ref.read(currentCommunityIdProvider.notifier).state = uid;
    if (context.mounted) {
      
      Navigator.of(context).popUntil((route) => route.isFirst);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Topluluk silindi.")));
    } // Ayarlardan çık
    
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

    if (confirm == true) {
      // 1. Topluluğu sil
      await FirebaseFirestore.instance
          .collection('communities')
          .doc(communityId)
          .delete();

      // 2. Üyelikleri sil
      final members = await FirebaseFirestore.instance
          .collection('community_members')
          .where('community_id', isEqualTo: communityId)
          .get();
      for (var doc in members.docs) {
        await doc.reference.delete();
      }

      // 3. Ürünleri sil 
      final items = await FirebaseFirestore.instance
          .collection('items')
          .where('communityId', isEqualTo: communityId)
          .get();
      for (var doc in items.docs) {
        await doc.reference.delete();
      }

      // 4. Kişisel listeye dön
      ref.read(currentCommunityIdProvider.notifier).state =
          FirebaseAuth.instance.currentUser!.uid;

      Navigator.pop(context); // Ekranı kapat
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Topluluk silindi.")));
    }
  }
}
