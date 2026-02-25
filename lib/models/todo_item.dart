class TodoItem {
  final String id;
  final String title;
  final bool isDone;
  final String category;
  final String communityId; 
  final String addedBy;

  TodoItem({
    required this.id,
    required this.title,
    this.isDone = false,
    this.category = 'Genel',
    required this.communityId,
    this.addedBy = '',
  });

  factory TodoItem.fromMap(Map<String, dynamic> map, String docId) {
    return TodoItem(
      id: docId,
      title: map['title'] ?? '',
      isDone: map['isDone'] ?? false,
      category: map['category'] ?? 'Genel',
      communityId: map['communityId'] ?? 'personal', // Varsayılan: Kişisel
      addedBy: map['addedBy'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'isDone': isDone,
      'category': category,
      'communityId': communityId,
      'addedBy': addedBy,
      'timestamp': DateTime.now(),
    };
  }
}