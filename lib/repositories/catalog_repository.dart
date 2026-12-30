import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/market.dart';
import '../models/recipe.dart';

/// Katalog koleksiyonları (`markets`, `recipes`, `categories`) salt okunur erişim.
class CatalogRepository {
  CatalogRepository({FirebaseFirestore? firestore}) : _firestore = firestore;

  final FirebaseFirestore? _firestore;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  Future<List<Market>> getMarkets() async {
    final snapshot = await _db.collection('markets').get();
    return snapshot.docs
        .map((doc) => Market.fromMap(doc.data(), doc.id))
        .toList();
  }

  Stream<List<Recipe>> watchRecipes() {
    return _db.collection('recipes').snapshots().map((snapshot) => snapshot
        .docs
        .map((doc) => Recipe.fromMap(doc.data(), doc.id))
        .toList());
  }

  Stream<List<String>> watchActiveCategories() {
    return _db
        .collection('categories')
        .where('is_active', isEqualTo: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => doc.data()['name'])
            .whereType<String>()
            .toList());
  }
}

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return CatalogRepository();
});
