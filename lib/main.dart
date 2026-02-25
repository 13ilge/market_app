import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

// --- IMPORTLAR ---
import 'services/background_service.dart';
import 'features/home/home_screen.dart';
import 'features/auth/auth_screen.dart';
import 'providers/theme_provider.dart';

// ---------------------------------------------------------
// 1. MARKETLERİ YÜKLEME (SENİN YAZDIĞIN ÇÖKMEYEN KOD)
// ---------------------------------------------------------
Future<void> uploadMarketsToFirestore() async {
  final collection = FirebaseFirestore.instance.collection('markets');

  try {
    // 1. JSON DOSYASINI OKU
    final String jsonString = await rootBundle.loadString('assets/markets.json');
    final Map<String, dynamic> jsonData = json.decode(jsonString);

    // Overpass verisi "elements" listesi içinde gelir
    final List<dynamic> elements = jsonData['elements'];

    if (elements.isEmpty) {
      print("JSON boş veya format hatalı.");
      return;
    }

    print("Overpass Turbo'dan ${elements.length} adet ham veri okundu.");

    // 2. VERİTABANINI TEMİZLE
    final snapshot = await collection.get();
    final batch = FirebaseFirestore.instance.batch();

    if (snapshot.docs.isNotEmpty) {
      print("Eski veriler temizleniyor...");
      for (var doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
    }

    // 3. VERİLERİ DÖNÜŞTÜR VE EKLE
    int addedCount = 0;

    for (var item in elements) {
      // Marketin Adı (Tags içindedir)
      String? name = item['tags']?['name'];

      // İsmi olmayan veriyi atla
      if (name == null) continue;

      double lat = 0.0;
      double lng = 0.0;

      // Koordinatları Bulma Mantığı (Node vs Way farkı)
      if (item['lat'] != null && item['lon'] != null) {
        lat = item['lat'];
        lng = item['lon'];
      } else if (item['center'] != null) {
        lat = item['center']['lat'];
        lng = item['center']['lon'];
      } else {
        continue;
      }

      // Veritabanına Eklenecek Obje
      var docRef = collection.doc();
      batch.set(docRef, {
        'name': name,
        'lat': lat,
        'lng': lng,
        'source': 'OpenStreetMap',
        'type': item['tags']?['shop'] ?? 'market'
      });

      addedCount++;
    }

    // 4. İŞLEMİ ONAYLA
    await batch.commit();
    print("✅ BAŞARILI! Toplam $addedCount adet gerçek market yüklendi.");
    
  } catch (e) {
    print("Market yükleme hatası: $e");
  }
}


Future<void> createMissingTables() async {
  final firestore = FirebaseFirestore.instance;

  final catSnap = await firestore.collection('categories').limit(1).get();
  if (catSnap.docs.isEmpty) {
    List<String> cats = ['Market', 'Manav', 'Şarküteri', 'Eczane', 'Diğer'];
    for (var c in cats) {
      await firestore.collection('categories').add({
        'name': c,
        'created_at': FieldValue.serverTimestamp(),
        'is_active': true,
      });
    }
    print("✅ Tablo 7 (Categories) oluşturuldu.");
  }

  final feedSnap = await firestore.collection('feedbacks').limit(1).get();
  if (feedSnap.docs.isEmpty) {
    await firestore.collection('feedbacks').add({
      'user_id': 'system_test',
      'message': 'Uygulama harika çalışıyor!',
      'rating': 5,
      'timestamp': FieldValue.serverTimestamp(),
    });
    print("✅ Tablo 8 (Feedbacks) oluşturuldu.");
  }

  final setSnap = await firestore.collection('app_settings').doc('config').get();
  if (!setSnap.exists) {
    await firestore.collection('app_settings').doc('config').set({
      'min_version': '1.0.0',
      'maintenance_mode': false,
      'welcome_message': 'Hoşgeldiniz!',
    });
    print("✅ Tablo 9 (App Settings) oluşturuldu.");
  }

  final statSnap = await firestore.collection('usage_stats').limit(1).get();
  if (statSnap.docs.isEmpty) {
    await firestore.collection('usage_stats').add({
      'event': 'app_start',
      'platform': 'android',
      'timestamp': FieldValue.serverTimestamp(),
    });
    print("✅ Tablo 10 (Usage Stats) oluşturuldu.");
  }
  final recipeSnap = await firestore.collection('recipes').limit(1).get();
  if (recipeSnap.docs.isEmpty) {
    // Örnek Tarifler
    await firestore.collection('recipes').add({
      'title': 'Menemen',
      'ingredients': ['Domates', 'Yeşil Biber', 'Yumurta', 'Sıvı Yağ'],
      'description': 'Soğanlı mı soğansız mı? Malzemeleri al karar verirsin.'
    });

    await firestore.collection('recipes').add({
      'title': 'Mercimek Çorbası',
      'ingredients': ['Kırmızı Mercimek', 'Soğan', 'Havuç', 'Salça'],
      'description': 'Lokanta usulü süzme mercimek çorbası için malzemeler.'
    });

    await firestore.collection('recipes').add({
      'title': 'Kek',
      'ingredients': ['Un', 'Şeker', 'Yumurta', 'Kabartma Tozu', 'Süt'],
      'description': 'Çayın yanına klasik anne keki.'
    });

    print("✅ Tablo 11 (Recipes) oluşturuldu.");
  }
}

// ---------------------------------------------------------
// MAIN FONKSİYONU
// ---------------------------------------------------------
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  await initializeService();

  // --- İLK ÇALIŞTIRMADA BUNLARI AÇIK TUT ---
  // Marketler yüklendiyse ve tablolar oluştuysa sonra bunları yorum satırı yapabilirsin.
  await uploadMarketsToFirestore(); 
  await createMissingTables(); 

  runApp(const ProviderScope(child: MarketApp()));
}

class MarketApp extends ConsumerWidget { // StatelessWidget yerine ConsumerWidget
  const MarketApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Provider'ı dinle (Tema değişirse burası yeniden çizilir)
    final themeMode = ref.watch(themeProvider);

    return MaterialApp(
      title: 'Market App',
      debugShowCheckedModeBanner: false,
      
      // --- TEMA AYARLARI ---
      themeMode: themeMode, // Canlı değişen kısım
      
      // Açık Tema (Light)
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue, 
          brightness: Brightness.light
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          backgroundColor: Colors.blue,
          foregroundColor: Colors.white
        )
      ),
      
      // Karanlık Tema (Dark)
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue, 
          brightness: Brightness.dark
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF121212), // Koyu gri
      ),
      // ---------------------

      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasData) {
            return const HomeScreen();
          }
          return const AuthScreen();
        },
      ),
    );
  }
}