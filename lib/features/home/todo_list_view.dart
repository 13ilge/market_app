import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/todo_item.dart';
import '../../providers/todo_provider.dart';
import '../../utils/ingredient_matcher.dart';
import '../../utils/todo_filter.dart';

class TodoListView extends ConsumerStatefulWidget {
  const TodoListView({super.key});

  @override
  ConsumerState<TodoListView> createState() => _TodoListViewState();
}

class _TodoListViewState extends ConsumerState<TodoListView> {
  final TextEditingController _searchController = TextEditingController();
  String? _selectedCategory;
  bool _hideCompleted = false;
  bool _isClearing = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {});
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _selectedCategory = null;
      _hideCompleted = false;
    });
  }

  Future<void> _confirmClearCompleted(int completedCount) async {
    if (_isClearing) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tamamlananları Temizle'),
        content: Text(
          '$completedCount tamamlanan ürün kalıcı olarak silinsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Temizle'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isClearing = true);
    try {
      final count = await ref.read(todoServiceProvider).clearCompleted();
      if (!mounted) return;
      final message = count == 0
          ? 'Silinecek tamamlanan ürün bulunamadı.'
          : '$count tamamlanan ürün silindi.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (e) {
      debugPrint('Tamamlanan ürünler temizlenemedi: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tamamlanan ürünler temizlenemedi. Tekrar deneyin.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isClearing = false);
      }
    }
  }

  Future<void> _toggleTodo(TodoItem todo) async {
    try {
      await ref.read(todoServiceProvider).toggleStatus(todo.id, todo.isDone);
    } catch (e) {
      debugPrint('Ürün durumu güncellenemedi: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ürün durumu güncellenemedi.')),
      );
    }
  }

  Future<void> _deleteTodo(TodoItem todo) async {
    try {
      await ref.read(todoServiceProvider).deleteTodo(todo.id);
    } catch (e) {
      debugPrint('Ürün silinemedi: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ürün silinemedi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Topluluk değişince arama/filtre durumu sıfırlansın.
    ref.listen<String?>(currentCommunityIdProvider, (previous, next) {
      if (previous != next) {
        _searchController.clear();
        if (mounted) {
          setState(() {
            _selectedCategory = null;
            _hideCompleted = false;
          });
        }
      }
    });

    // Seçili kategorideki son ürün silinince state'teki seçimi de temizle;
    // kategoriye sonradan yeni ürün eklenirse liste kendiliğinden filtrelenmesin.
    ref.listen<AsyncValue<List<TodoItem>>>(todoStreamProvider, (previous, next) {
      final items = next.valueOrNull;
      final selected = _selectedCategory;
      if (items == null || selected == null) return;

      final stillExists = TodoFilter.extractCategories(items).any(
        (category) =>
            IngredientMatcher.normalize(category) ==
            IngredientMatcher.normalize(selected),
      );
      if (!stillExists && mounted) {
        setState(() => _selectedCategory = null);
      }
    });

    final todosAsync = ref.watch(todoStreamProvider);

    return todosAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) => Center(child: Text('Hata: $error')),
      data: (todos) {
        if (todos.isEmpty) {
          return const Center(child: Text("Liste boş. Sağ üstten ekle!"));
        }

        final categories = TodoFilter.extractCategories(todos);
        // Seçili kategorideki son ürün silindiyse görünmeyen filtrede takılma.
        final effectiveCategory = _selectedCategory != null &&
                categories.any((category) =>
                    IngredientMatcher.normalize(category) ==
                    IngredientMatcher.normalize(_selectedCategory!))
            ? _selectedCategory
            : null;

        final filtered = TodoFilter.filterTodos(
          todos,
          query: _searchController.text,
          category: effectiveCategory,
          hideCompleted: _hideCompleted,
        );
        final completedCount = todos.where((item) => item.isDone).length;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Ürün ara...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          tooltip: 'Aramayı temizle',
                          onPressed: _clearSearch,
                        ),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            SizedBox(
              height: 48,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Tümü'),
                      selected: effectiveCategory == null,
                      onSelected: _isClearing
                          ? null
                          : (_) => setState(() => _selectedCategory = null),
                    ),
                    ...categories.map(
                      (category) => Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(category),
                          selected: effectiveCategory != null &&
                              IngredientMatcher.normalize(effectiveCategory) ==
                                  IngredientMatcher.normalize(category),
                          onSelected: _isClearing
                              ? null
                              : (selected) => setState(() {
                                    _selectedCategory =
                                        selected ? category : null;
                                  }),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilterChip(
                    label: const Text('Tamamlananları gizle'),
                    selected: _hideCompleted,
                    onSelected: _isClearing
                        ? null
                        : (selected) => setState(() => _hideCompleted = selected),
                  ),
                  if (completedCount > 0)
                    TextButton.icon(
                      onPressed: _isClearing
                          ? null
                          : () => _confirmClearCompleted(completedCount),
                      icon: _isClearing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cleaning_services_outlined),
                      label: const Text('Tamamlananları Temizle'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Filtreye uygun ürün yok.'),
                          TextButton(
                            onPressed: _isClearing ? null : _clearFilters,
                            child: const Text('Filtreleri temizle'),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(top: 4, bottom: 12),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final todo = filtered[index];
                        return Card(
                          child: ListTile(
                            leading: Checkbox(
                              value: todo.isDone,
                              onChanged: _isClearing
                                  ? null
                                  : (val) => _toggleTodo(todo),
                            ),
                            title: Text(
                              todo.title,
                              style: TextStyle(
                                decoration: todo.isDone
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: todo.isDone ? Colors.grey : null,
                              ),
                            ),
                            subtitle: Text(
                              "${todo.category} • Ekleyen: ${todo.addedBy}",
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: _isClearing
                                  ? null
                                  : () => _deleteTodo(todo),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
