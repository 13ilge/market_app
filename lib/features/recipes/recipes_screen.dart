import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/recipe.dart';
import '../../providers/catalog_providers.dart';
import '../../providers/todo_provider.dart';
import '../../utils/ingredient_matcher.dart';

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
            itemBuilder: (context, index) => _RecipeCard(
              key: ValueKey(recipes[index].id),
              recipe: recipes[index],
            ),
          );
        },
      ),
    );
  }
}

class _RecipeCard extends ConsumerStatefulWidget {
  const _RecipeCard({super.key, required this.recipe});

  final Recipe recipe;

  @override
  ConsumerState<_RecipeCard> createState() => _RecipeCardState();
}

class _RecipeCardState extends ConsumerState<_RecipeCard> {
  /// Kullanıcının tikini kaldırdığı normalize malzeme anahtarları.
  /// Seçili set yerine bunu tutmak, arka plandan liste güncellendiğinde
  /// kullanıcının seçimlerinin sıfırlanmasını engeller.
  final Set<String> _deselectedKeys = {};
  bool _isAdding = false;

  Future<void> _addSelected() async {
    if (_isAdding) return;

    final ingredients =
        IngredientMatcher.uniqueIngredients(widget.recipe.ingredients);
    final activeKeys = ref
            .read(todoStreamProvider)
            .valueOrNull
            ?.where((item) => !item.isDone)
            .map((item) => IngredientMatcher.normalize(item.title))
            .toSet() ??
        const <String>{};

    final selected = ingredients.where((ingredient) {
      final key = IngredientMatcher.normalize(ingredient);
      return !activeKeys.contains(key) && !_deselectedKeys.contains(key);
    }).toList();

    if (selected.isEmpty) return;

    setState(() => _isAdding = true);
    try {
      final result = await ref
          .read(todoServiceProvider)
          .addMissingIngredients(titles: selected, category: 'Market');

      if (!mounted) return;

      final String message;
      final Color color;
      if (result.failed > 0) {
        color = Colors.redAccent;
        message = result.added > 0
            ? '${result.added} malzeme eklendi, ${result.failed} malzeme eklenemedi. Tekrar deneyin.'
            : '${result.failed} malzeme eklenemedi. Tekrar deneyin.';
      } else {
        color = Colors.green;
        final skippedPart = result.skipped > 0
            ? ', ${result.skipped} zaten listedeydi'
            : '';
        message = '${result.added} malzeme eklendi$skippedPart.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 3),
          backgroundColor: color,
        ),
      );
    } catch (e) {
      debugPrint('Tarif malzemeleri eklenemedi: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Malzemeler eklenemedi. Liste bilgisi alınamadı veya ağ hatası oluştu. Tekrar deneyin.',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isAdding = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final todoAsync = ref.watch(todoStreamProvider);
    final ingredients =
        IngredientMatcher.uniqueIngredients(widget.recipe.ingredients);

    final listLoading = todoAsync.isLoading && !todoAsync.hasValue;
    final hasListError = todoAsync.hasError;
    final activeKeys = todoAsync.valueOrNull == null
        ? const <String>{}
        : todoAsync.valueOrNull!
            .where((item) => !item.isDone)
            .map((item) => IngredientMatcher.normalize(item.title))
            .toSet();

    final missingKeys = ingredients
        .map(IngredientMatcher.normalize)
        .where((key) => !activeKeys.contains(key))
        .toList();
    final missingCount = missingKeys.length;

    final selectedCount = ingredients.where((ingredient) {
      final key = IngredientMatcher.normalize(ingredient);
      return !activeKeys.contains(key) && !_deselectedKeys.contains(key);
    }).length;

    String buttonLabel;
    VoidCallback? onPressed;
    if (ingredients.isEmpty) {
      buttonLabel = 'Malzeme yok';
    } else if (hasListError) {
      buttonLabel = 'Liste bilgisi alınamadı';
    } else if (missingCount == 0) {
      buttonLabel = 'Tüm malzemeler listede';
    } else if (_isAdding) {
      buttonLabel = 'Ekleniyor...';
      onPressed = null;
    } else {
      buttonLabel = 'Seçilenleri Listeye Ekle ($selectedCount)';
      if (!listLoading && selectedCount > 0) {
        onPressed = _addSelected;
      }
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: const Icon(Icons.restaurant_menu, color: Colors.orange),
        title: Text(
          widget.recipe.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          widget.recipe.description,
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

                if (listLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(),
                  ),

                if (hasListError)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      "Liste bilgisi alınamadı. Malzemeler şu an eklenemiyor.",
                      style: TextStyle(color: Colors.red),
                    ),
                  ),

                if (ingredients.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text("Malzeme bilgisi yok."),
                  )
                else
                  ...ingredients.map((ingredient) {
                    final key = IngredientMatcher.normalize(ingredient);
                    final alreadyInList = activeKeys.contains(key);
                    final selected =
                        !alreadyInList && !_deselectedKeys.contains(key);
                    return CheckboxListTile(
                      value: alreadyInList ? true : selected,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      title: Text(ingredient),
                      subtitle:
                          alreadyInList ? const Text("Listede var") : null,
                      onChanged: (alreadyInList ||
                              listLoading ||
                              _isAdding ||
                              hasListError)
                          ? null
                          : (checked) {
                              setState(() {
                                if (checked == true) {
                                  _deselectedKeys.remove(key);
                                } else {
                                  _deselectedKeys.add(key);
                                }
                              });
                            },
                    );
                  }),

                if (missingCount >= 2 &&
                    !hasListError &&
                    !listLoading &&
                    ingredients.isNotEmpty)
                  Row(
                    children: [
                      TextButton(
                        onPressed: _isAdding
                            ? null
                            : () => setState(() {
                                  _deselectedKeys.removeAll(missingKeys.toSet());
                                }),
                        child: const Text("Tümünü seç"),
                      ),
                      TextButton(
                        onPressed: _isAdding
                            ? null
                            : () => setState(() {
                                  _deselectedKeys.addAll(missingKeys.toSet());
                                }),
                        child: const Text("Temizle"),
                      ),
                    ],
                  ),

                const SizedBox(height: 15),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: onPressed,
                    icon: _isAdding
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.add_shopping_cart),
                    label: Text(buttonLabel),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
