import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../providers/todo_provider.dart';
import '../map/map_screen.dart';
import 'todo_list_view.dart';
import 'community_drawer.dart';
import '../../providers/theme_provider.dart'; //

final homeTabIndexProvider = StateProvider<int>((ref) => 0);

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    await [
      Permission.location,
      Permission.notification,
      Permission.camera,
    ].request();
  }

  void _showAddDialog() {
    final textController = TextEditingController();
    String? selectedCategory;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Yeni Ürün Ekle"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: textController,
              decoration: const InputDecoration(hintText: "Örn: Süt, Ekmek"),
              autofocus: true,
            ),
            const SizedBox(height: 20),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('categories')
                  .where('is_active', isEqualTo: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox();

                List<DropdownMenuItem<String>> categoryItems = [];
                for (var doc in snapshot.data!.docs) {
                  var name = doc['name'];
                  categoryItems.add(
                    DropdownMenuItem(value: name, child: Text(name)),
                  );
                }
                if (categoryItems.isEmpty) {
                  categoryItems.add(
                    const DropdownMenuItem(
                      value: 'Genel',
                      child: Text('Genel'),
                    ),
                  );
                }

                return DropdownButtonFormField<String>(
                  decoration: const InputDecoration(
                    labelText: "Kategori Seç",
                    border: OutlineInputBorder(),
                  ),
                  value: selectedCategory,
                  items: categoryItems,
                  onChanged: (val) => selectedCategory = val,
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("İptal"),
          ),
          ElevatedButton(
            onPressed: () {
              if (textController.text.isNotEmpty) {
                ref
                    .read(todoServiceProvider)
                    .addTodo(
                      textController.text.trim(),
                      selectedCategory ?? 'Market',
                    );
                Navigator.pop(ctx);
              }
            },
            child: const Text("Ekle"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    // anlık sayfa indeksini oku
    final currentIndex = ref.watch(homeTabIndexProvider);

    final List<Widget> pages = [const TodoListView(), const MapScreen()];

    final List<String> titles = ["Alışveriş Listesi", "Market Haritası"];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[currentIndex]),
        actions: [
          if (currentIndex == 0)
            IconButton(icon: const Icon(Icons.add), onPressed: _showAddDialog),
        ],
      ),
      drawer: const CommunityDrawer(),
      body: pages[currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (int index) {
          ref.read(homeTabIndexProvider.notifier).state = index;
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.list), label: 'Liste'),
          NavigationDestination(icon: Icon(Icons.map), label: 'Harita'),
        ],
      ),
    );
  }
}
