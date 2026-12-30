class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.description,
    required this.ingredients,
  });

  final String id;
  final String title;
  final String description;
  final List<String> ingredients;

  factory Recipe.fromMap(Map<String, dynamic> map, String id) {
    final rawIngredients = map['ingredients'];
    return Recipe(
      id: id,
      title: map['title'] is String ? map['title'] as String : 'Tarif',
      description:
          map['description'] is String ? map['description'] as String : '',
      ingredients: rawIngredients is List
          ? rawIngredients.map((e) => e.toString()).toList()
          : const [],
    );
  }
}
