import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

const int _batchSize = 400;

/// Firestore başlangıç verilerini yalnızca açıkça istendiğinde ve debug
/// derlemede yükler. Çalıştırmak için:
/// `flutter run --dart-define=SEED_FIRESTORE=true`
Future<void> seedFirestore() async {
  if (!kDebugMode || !const bool.fromEnvironment('SEED_FIRESTORE')) {
    return;
  }
  await _seedMarkets();
  await _createMissingTables();
}

double? _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return null;
}

Future<void> _seedMarkets() async {
  final collection = FirebaseFirestore.instance.collection('markets');

  try {
    // Tüm koleksiyonu çekmeden tek okumayla dolu mu kontrol et.
    final existing = await collection.limit(1).get();
    if (existing.docs.isNotEmpty) {
      debugPrint('Seed: markets koleksiyonu dolu, yükleme atlandı.');
      return;
    }

    final jsonString = await rootBundle.loadString('assets/markets.json');
    final jsonData = json.decode(jsonString) as Map<String, dynamic>;
    final elements = jsonData['elements'] as List<dynamic>? ?? const [];

    if (elements.isEmpty) {
      debugPrint('Seed: markets.json boş veya format hatalı.');
      return;
    }

    debugPrint('Seed: ${elements.length} ham market verisi okundu.');

    final entries = <MapEntry<DocumentReference<Map<String, dynamic>>, Map<String, dynamic>>>[];

    for (final item in elements) {
      if (item is! Map) continue;
      final tags = item['tags'];
      if (tags is! Map) continue;

      final name = tags['name']?.toString();
      if (name == null || name.isEmpty) continue;

      final center = item['center'];
      final lat = _asDouble(item['lat'] ?? (center is Map ? center['lat'] : null));
      final lng = _asDouble(item['lon'] ?? (center is Map ? center['lon'] : null));
      if (lat == null || lng == null) continue;

      final osmType = item['type']?.toString();
      final osmId = item['id']?.toString();
      final docRef = (osmType != null && osmId != null)
          ? collection.doc('osm_${osmType}_$osmId')
          : collection.doc();

      entries.add(MapEntry(docRef, {
        'name': name,
        'lat': lat,
        'lng': lng,
        'source': 'OpenStreetMap',
        'type': tags['shop'] ?? 'market',
      }));
    }

    // Firestore batch limiti 500; güvenli tarafta kalarak 400'erli parçala.
    for (var start = 0; start < entries.length; start += _batchSize) {
      final end = (start + _batchSize < entries.length)
          ? start + _batchSize
          : entries.length;
      final batch = FirebaseFirestore.instance.batch();
      for (var i = start; i < end; i++) {
        batch.set(entries[i].key, entries[i].value, SetOptions(merge: true));
      }
      await batch.commit();
    }

    debugPrint('Seed: ${entries.length} market yüklendi.');
  } catch (e) {
    debugPrint('Seed: market yükleme hatası: $e');
  }
}

Future<void> _createMissingTables() async {
  final firestore = FirebaseFirestore.instance;

  final catSnap = await firestore.collection('categories').limit(1).get();
  if (catSnap.docs.isEmpty) {
    const cats = ['Market', 'Manav', 'Şarküteri', 'Eczane', 'Diğer'];
    for (final c in cats) {
      await firestore.collection('categories').add({
        'name': c,
        'created_at': FieldValue.serverTimestamp(),
        'is_active': true,
      });
    }
    debugPrint('Seed: categories koleksiyonu oluşturuldu.');
  }

  final feedSnap = await firestore.collection('feedbacks').limit(1).get();
  if (feedSnap.docs.isEmpty) {
    await firestore.collection('feedbacks').add({
      'user_id': 'system_test',
      'message': 'Uygulama harika çalışıyor!',
      'rating': 5,
      'timestamp': FieldValue.serverTimestamp(),
    });
    debugPrint('Seed: feedbacks koleksiyonu oluşturuldu.');
  }

  final setSnap = await firestore.collection('app_settings').doc('config').get();
  if (!setSnap.exists) {
    await firestore.collection('app_settings').doc('config').set({
      'min_version': '1.0.0',
      'maintenance_mode': false,
      'welcome_message': 'Hoşgeldiniz!',
    });
    debugPrint('Seed: app_settings/config oluşturuldu.');
  }

  final statSnap = await firestore.collection('usage_stats').limit(1).get();
  if (statSnap.docs.isEmpty) {
    await firestore.collection('usage_stats').add({
      'event': 'app_start',
      'platform': 'android',
      'timestamp': FieldValue.serverTimestamp(),
    });
    debugPrint('Seed: usage_stats koleksiyonu oluşturuldu.');
  }

  final recipeSnap = await firestore.collection('recipes').limit(1).get();
  if (recipeSnap.docs.isEmpty) {
    await firestore.collection('recipes').add({
      'title': 'Menemen',
      'ingredients': ['Domates', 'Yeşil Biber', 'Yumurta', 'Sıvı Yağ'],
      'description': 'Soğanlı mı soğansız mı? Malzemeleri al karar verirsin.',
    });

    await firestore.collection('recipes').add({
      'title': 'Mercimek Çorbası',
      'ingredients': ['Kırmızı Mercimek', 'Soğan', 'Havuç', 'Salça'],
      'description': 'Lokanta usulü süzme mercimek çorbası için malzemeler.',
    });

    await firestore.collection('recipes').add({
      'title': 'Kek',
      'ingredients': ['Un', 'Şeker', 'Yumurta', 'Kabartma Tozu', 'Süt'],
      'description': 'Çayın yanına klasik anne keki.',
    });

    debugPrint('Seed: recipes koleksiyonu oluşturuldu.');
  }
}
