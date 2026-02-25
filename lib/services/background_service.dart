import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

Future<void> initializeService() async {
  final service = FlutterBackgroundService();

  
  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'my_foreground',
    'Arka Plan Takibi',
    description: 'Konum takibi arka planda devam ediyor',
    importance: Importance.low, 
  );

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: true,
      isForegroundMode: true,
      notificationChannelId: 'my_foreground',
      
      
      initialNotificationTitle: 'Market Radarı',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: true,
      onForeground: onStart,
    ),
  );
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
  } catch (e) {
    // Firebase zaten açıksa devam et
  }

  final FlutterLocalNotificationsPlugin localNotifications =
      FlutterLocalNotificationsPlugin();
  
  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');
  const InitializationSettings initializationSettings =
      InitializationSettings(android: initializationSettingsAndroid);
  
  await localNotifications.initialize(initializationSettings);
  
  final myUid = FirebaseAuth.instance.currentUser?.uid;

  if (myUid != null) {
    
    FirebaseFirestore.instance
        .collection('activity_logs')
        .orderBy('timestamp', descending: true)
        .limit(1) // Sadece en son olayı takip et
        .snapshots()
        .listen((snapshot) async {
      
      if (snapshot.docs.isEmpty) return;

      final log = snapshot.docs.first.data();
      
     
      if (log['timestamp'] == null) return;
      
      Timestamp logTime = log['timestamp'];
      if (DateTime.now().difference(logTime.toDate()).inMinutes > 2) {
        return; 
      }

      final String actionUserId = log['user_id'];
      
      
      if (actionUserId != myUid) {
        
        final String userName = log['user_name'] ?? "Birisi";
        final String itemTitle = log['item_title'] ?? "bir ürün";
        
        // Bildirim Detayları
        const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
          'activity_channel',
          'Liste Hareketleri',
          importance: Importance.high,
          priority: Priority.high,
        );
        const NotificationDetails details = NotificationDetails(android: androidDetails);

        // Bildirimi Göster
        await localNotifications.show(
          DateTime.now().millisecond, // Benzersiz ID
          "📝 Liste Güncellendi",
          "$userName, '$itemTitle' ekledi.",
          details,
        );
      }
    });
  }

  // Market Verileri


  bool notificationSent = false;

  
  const LocationSettings locationSettings = LocationSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: 0, 
  );

  Geolocator.getPositionStream(locationSettings: locationSettings)
      .listen((Position position) async {
    
   

    try {
      
      final querySnapshot = await FirebaseFirestore.instance
          .collection('items')
          .where('category', isEqualTo: 'Market')
          .where('isDone', isEqualTo: false)
          .get();

      if (querySnapshot.docs.isEmpty) return;
      final marketDocs = await FirebaseFirestore.instance.collection('markets').get();
      final markets = marketDocs.docs.map((doc) => doc.data()).toList();
      
      double minDistance = double.infinity;
      Map<String, dynamic>? closestMarket;

      for (var market in markets) {
        double dist = Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          market['lat'],
          market['lng'],
        );
        if (dist < minDistance) {
          minDistance = dist;
          closestMarket = market;
        }
      }

      
      if (closestMarket != null && minDistance < 100) {
        if (!notificationSent) {
          
          const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
            'market_alert_channel', 
            'Market Uyarıları',
            importance: Importance.max, 
            priority: Priority.high,
          );
          const NotificationDetails details = NotificationDetails(android: androidDetails);

          await localNotifications.show(
            DateTime.now().millisecond,
            "🛒 ${closestMarket['name']} Yakınında!",
            "Eksikleri almayı unutma!",
            details,
          );
          
          notificationSent = true;
          
          Future.delayed(const Duration(minutes: 2), () {
            notificationSent = false;
          });
        }
      } else {
        if (minDistance > 600) notificationSent = false;
      }

    } catch (e) {
      print("Hata: $e"); // Hata olursa sadece konsola yaz
    }
  });
}