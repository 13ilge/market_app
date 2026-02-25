import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/todo_provider.dart';

class TodoListView extends ConsumerWidget {
  const TodoListView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Veriyi canlı dinle
    final todosAsync = ref.watch(todoStreamProvider);
    // Servisi çağır 
    final todoService = ref.read(todoServiceProvider);

    return todosAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(child: Text('Hata: $err')),
      data: (todos) {
        if (todos.isEmpty) {
          return const Center(child: Text("Liste boş. Sağ alttan ekle!"));
        }
        return ListView.builder(
          itemCount: todos.length,
          itemBuilder: (context, index) {
            final todo = todos[index];
            return Card(
            child: ListTile(
              leading: Checkbox(
                value: todo.isDone,
                onChanged: (val) {
                  ref.read(todoServiceProvider).toggleStatus(todo.id, todo.isDone);
                },
              ),
              title: Text(
                todo.title,
                style: TextStyle(
                  decoration: todo.isDone ? TextDecoration.lineThrough : null,
                  color: todo.isDone ? Colors.grey : null,
                ),
              ),
              
              subtitle: Text(
                "${todo.category} • Ekleyen: ${todo.addedBy}", 
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () {
                  ref.read(todoServiceProvider).deleteTodo(todo.id);
                },
              ),
            ),
          );
          },
        );
      },
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Market': return Icons.shopping_cart;
      case 'Eczane': return Icons.local_pharmacy;
      case 'Manav': return Icons.local_florist;
      default: return Icons.check_box_outline_blank;
    }
  }
}