import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../providers/catalog_providers.dart';
import '../../providers/todo_provider.dart';
import '../map/map_screen.dart';
import 'community_drawer.dart';
import 'todo_list_view.dart';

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
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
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
              Consumer(
                builder: (context, ref, _) {
                  final categoriesAsync = ref.watch(activeCategoriesProvider);
                  return categoriesAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (error, stackTrace) =>
                        const Text("Kategoriler yüklenemedi"),
                    data: (names) {
                      final categories =
                          names.isEmpty ? const ['Genel'] : names;
                      return DropdownButtonFormField<String>(
                        decoration: const InputDecoration(
                          labelText: "Kategori Seç",
                          border: OutlineInputBorder(),
                        ),
                        initialValue: selectedCategory,
                        items: categories
                            .map((name) => DropdownMenuItem(
                                  value: name,
                                  child: Text(name),
                                ))
                            .toList(),
                        onChanged: (val) =>
                            setDialogState(() => selectedCategory = val),
                      );
                    },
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
                final title = textController.text.trim();
                if (title.isNotEmpty) {
                  ref.read(todoServiceProvider).addTodo(
                        title,
                        selectedCategory ?? 'Market',
                      );
                  Navigator.pop(ctx);
                }
              },
              child: const Text("Ekle"),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
