import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../providers/todo_provider.dart'; // Listeye ekleme yapmak için lazım

class RecipesScreen extends ConsumerWidget {
  const RecipesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Ne Pişirsem?"),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('recipes').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text("Hata oluştu"));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          final docs = snapshot.data!.docs;

          if (docs.isEmpty) {
            return const Center(child: Text("Henüz tarif eklenmemiş."));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final title = data['title'] ?? 'Tarif';
              final desc = data['description'] ?? '';
              final ingredients = List<String>.from(data['ingredients'] ?? []);

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ExpansionTile(
                  leading: const Icon(Icons.restaurant_menu, color: Colors.orange),
                  title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(desc, maxLines: 1, overflow: TextOverflow.ellipsis),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Gerekli Malzemeler:", style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 5),
                          
                          ...ingredients.map((e) => Text("• $e")),
                          
                          const SizedBox(height: 15),
                          
                          
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                _addIngredientsToList(ref, ingredients, context);
                              },
                              icon: const Icon(Icons.add_shopping_cart),
                              label: const Text("Malzemeleri Listeye Ekle"),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          )
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  
  void _addIngredientsToList(WidgetRef ref, List<String> ingredients, BuildContext context) {
    final todoService = ref.read(todoServiceProvider);
    
    for (var item in ingredients) {
      
      todoService.addTodo(item, 'Market');
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("${ingredients.length} malzeme listeye eklendi! ✅"),
        duration: const Duration(seconds: 2),
        backgroundColor: Colors.green,
      ),
    );
  }
}