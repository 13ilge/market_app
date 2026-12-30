import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

// --- IMPORTLAR ---
import 'services/background_service.dart';
import 'features/home/home_screen.dart';
import 'features/auth/auth_screen.dart';
import 'providers/theme_provider.dart';
import 'services/seed_service.dart';

// ---------------------------------------------------------
// MAIN FONKSİYONU
// ---------------------------------------------------------
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  await initializeService();

  // Seed yalnızca açıkça istenirse ve debug derlemede çalışır:
  // flutter run --dart-define=SEED_FIRESTORE=true
  if (kDebugMode && const bool.fromEnvironment('SEED_FIRESTORE')) {
    await seedFirestore();
  }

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