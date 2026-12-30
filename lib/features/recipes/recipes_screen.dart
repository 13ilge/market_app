import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/catalog_providers.dart';
import '../../providers/todo_provider.dart'; // Listeye ekleme yapmak için

class RecipesScreen extends ConsumerWidget {
  const RecipesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recipesAsync = ref.watch(recipesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Ne Pişirsem?"),
      ),
      body: recipesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            const Center(child: Text("Tarifler yüklenemedi.")),
        data: (recipes) {
          if (recipes.isEmpty) {
            return const Center(child: Text("Henüz tarif eklenmemiş."));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: recipes.length,
            itemBuilder: (context, index) {
              final recipe = recipes[index];

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ExpansionTile(
                  leading: const Icon(Icons.restaurant_menu, color: Colors.orange),
                  title: Text(
                    recipe.title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    recipe.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Gerekli Malzemeler:",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 5),

                          ...recipe.ingredients.map((e) => Text("• $e")),

                          const SizedBox(height: 15),

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                _addIngredientsToList(
                                  ref,
                                  recipe.ingredients,
                                  context,
                                );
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

  void _addIngredientsToList(
    WidgetRef ref,
    List<String> ingredients,
    BuildContext context,
  ) {
    final todoService = ref.read(todoServiceProvider);

    for (final item in ingredients) {
      todoService.addTodo(item, 'Market');
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("${ingredients.length} malzeme listeye eklendi!"),
        duration: const Duration(seconds: 2),
        backgroundColor: Colors.green,
      ),
    );
  }
}
