import 'dart:async';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';

const Duration _marketCacheTtl = Duration(minutes: 10);
const Duration _marketCooldown = Duration(minutes: 30);
const Duration _staleLogThreshold = Duration(minutes: 2);
const double _nearMarketRadiusMeters = 100;
const int _locationDistanceFilterMeters = 50;
// Faz-2 kurallarında her istek/sorgu için en fazla 10 exists()/get() çağrısına
// izin verilir; bu nedenle whereIn parça boyutu 10'dur.
const int _firestoreWhereInLimit = 10;
const int _foregroundNotificationId = 888;

int _notificationIdCounter = 1000;

/// Android bildirim ID'leri 32-bit signed int olmalı ve foreground servis
/// bildirim ID'si (888) ile çakışmamalı.
int _nextNotificationId() {
  _notificationIdCounter++;
  if (_notificationIdCounter == _foregroundNotificationId) {
    _notificationIdCounter++;
  }
  return _notificationIdCounter;
}

class _Market {
  const _Market({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
  });

  final String id;
  final String name;
  final double lat;
  final double lng;
}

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
      foregroundServiceNotificationId: _foregroundNotificationId,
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
    debugPrint('Arka plan servisi: Firebase zaten açık ($e)');
  }

  final FlutterLocalNotificationsPlugin localNotifications =
      FlutterLocalNotificationsPlugin();

  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');
  const InitializationSettings initializationSettings =
      InitializationSettings(android: initializationSettingsAndroid);

  await localNotifications.initialize(initializationSettings);

  var sessionEpoch = 0;
  StreamSubscription<User?>? authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? activitySub;
  StreamSubscription<Position>? positionSub;

  Future<void> cancelTrackingStreams() async {
    await activitySub?.cancel();
    activitySub = null;
    await positionSub?.cancel();
    positionSub = null;
  }

  Future<void> applyAuthUser(User? user) async {
    // Epoch, herhangi bir await öncesinde sabitlenir; art arda gelen auth
    // geçişlerinde eski çağrı kendini güncel sanıp listener sızdıramaz.
    final epoch = ++sessionEpoch;
    await cancelTrackingStreams();
    if (epoch != sessionEpoch) return;

    if (user == null) {
      debugPrint('Arka plan servisi: oturum yok, takip durduruldu.');
      return;
    }

    final activity = await _listenActivityLogs(
      localNotifications,
      user.uid,
      isStale: () => epoch != sessionEpoch,
    );
    if (epoch != sessionEpoch) {
      await activity?.cancel();
      return;
    }
    activitySub = activity;

    final positions = _listenNearbyMarkets(
      localNotifications,
      user.uid,
      isStale: () => epoch != sessionEpoch,
    );
    if (epoch != sessionEpoch) {
      await positions.cancel();
      return;
    }
    positionSub = positions;
  }

  authSub = FirebaseAuth.instance
      .authStateChanges()
      .distinct((previous, next) => previous?.uid == next?.uid)
      .listen((user) {
    unawaited(applyAuthUser(user));
  });

  service.on('stopService').listen((event) async {
    sessionEpoch++;
    await cancelTrackingStreams();
    await authSub?.cancel();
    authSub = null;
    await service.stopSelf();
  });
}

Future<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?>
    _listenActivityLogs(
  FlutterLocalNotificationsPlugin localNotifications,
  String myUid, {
  required bool Function() isStale,
}) async {
  List<String> groupIds;

  try {
    final membershipSnapshot = await FirebaseFirestore.instance
        .collection('community_members')
        .where('user_id', isEqualTo: myUid)
        .get();

    if (isStale()) return null;

    groupIds = membershipSnapshot.docs
        .map((doc) => doc.data()['community_id'])
        .whereType<String>()
        .toSet()
        // whereIn en fazla 10 değer kabul eder; tek listener ilk 10 grubu dinler.
        .take(_firestoreWhereInLimit)
        .toList();
  } catch (e) {
    debugPrint('Arka plan servisi: topluluklar alınamadı: $e');
    return null;
  }

  if (isStale()) return null;

  // activity_logs yalnızca grup listeleri için yazılır; grup yoksa
  // whereIn: [] sorgusu Firestore'da hata verir, listener açılmaz.
  if (groupIds.isEmpty) {
    debugPrint('Arka plan servisi: kullanıcı hiçbir grupta değil.');
    return null;
  }

  String? lastProcessedLogId;

  return FirebaseFirestore.instance
      .collection('activity_logs')
      .where('community_id', whereIn: groupIds)
      .orderBy('timestamp', descending: true)
      .limit(1)
      .snapshots()
      .listen(
    (snapshot) async {
      if (isStale()) return;
      if (snapshot.docs.isEmpty) return;

      final doc = snapshot.docs.first;
      // Stream yeniden bağlandığında aynı log için tekrar bildirim atma.
      if (doc.id == lastProcessedLogId) return;
      lastProcessedLogId = doc.id;

      final log = doc.data();
      final logTimestamp = log['timestamp'];
      if (logTimestamp is! Timestamp) return;
      if (DateTime.now().difference(logTimestamp.toDate()) > _staleLogThreshold) {
        return;
      }

      final actionUserId = log['user_id'] as String?;
      if (actionUserId == null || actionUserId == myUid) return;

      final userName = log['user_name'] as String? ?? 'Birisi';
      final itemTitle = log['item_title'] as String? ?? 'bir ürün';

      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'activity_channel',
        'Liste Hareketleri',
        importance: Importance.high,
        priority: Priority.high,
      );
      const NotificationDetails details = NotificationDetails(android: androidDetails);

      await localNotifications.show(
        _nextNotificationId(),
        '📝 Liste Güncellendi',
        "$userName, '$itemTitle' ekledi.",
        details,
      );
    },
    onError: (Object error, StackTrace stackTrace) {
      debugPrint('Arka plan servisi: activity_logs dinleme hatası: $error');
    },
  );
}

StreamSubscription<Position> _listenNearbyMarkets(
  FlutterLocalNotificationsPlugin localNotifications,
  String myUid, {
  required bool Function() isStale,
}) {
  final List<_Market> cachedMarkets = [];
  DateTime? marketsFetchedAt;
  final Map<String, DateTime> lastNotifiedByMarket = {};

  Future<List<_Market>> loadMarkets() async {
    final now = DateTime.now();
    if (cachedMarkets.isNotEmpty &&
        marketsFetchedAt != null &&
        now.difference(marketsFetchedAt!) < _marketCacheTtl) {
      return cachedMarkets;
    }

    try {
      final marketDocs =
          await FirebaseFirestore.instance.collection('markets').get();
      if (isStale()) return const <_Market>[];

      final parsed = <_Market>[];

      for (final doc in marketDocs.docs) {
        final data = doc.data();
        final lat = (data['lat'] as num?)?.toDouble();
        final lng = (data['lng'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;

        parsed.add(_Market(
          id: doc.id,
          name: data['name'] as String? ?? 'Market',
          lat: lat,
          lng: lng,
        ));
      }

      cachedMarkets
        ..clear()
        ..addAll(parsed);
      marketsFetchedAt = now;
    } catch (e) {
      debugPrint('Arka plan servisi: marketler yüklenemedi: $e');
    }

    return cachedMarkets;
  }

  Future<List<String>> loadCommunityIds() async {
    final ids = <String>{myUid};

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('community_members')
          .where('user_id', isEqualTo: myUid)
          .get();

      if (isStale()) return const <String>[];

      for (final doc in snapshot.docs) {
        final id = doc.data()['community_id'];
        if (id is String && id.isNotEmpty) ids.add(id);
      }
    } catch (e) {
      debugPrint('Arka plan servisi: topluluklar yenilenemedi: $e');
    }

    return ids.toList();
  }

  Future<bool> hasMissingMarketItems(List<String> communityIds) async {
    for (var i = 0; i < communityIds.length; i += _firestoreWhereInLimit) {
      final end = (i + _firestoreWhereInLimit < communityIds.length)
          ? i + _firestoreWhereInLimit
          : communityIds.length;
      final chunk = communityIds.sublist(i, end);
      if (chunk.isEmpty) continue;

      final snapshot = await FirebaseFirestore.instance
          .collection('items')
          .where('communityId', whereIn: chunk)
          // Kanonik kategori adı 'Market'; UI tarafı normalize eşleştirir (#007).
          .where('category', isEqualTo: 'Market')
          .where('isDone', isEqualTo: false)
          .limit(1)
          .get();

      if (isStale()) return false;
      if (snapshot.docs.isNotEmpty) return true;
    }

    return false;
  }

  const LocationSettings locationSettings = LocationSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: _locationDistanceFilterMeters,
  );

  return Geolocator.getPositionStream(locationSettings: locationSettings).listen(
    (position) async {
      if (isStale()) return;
      try {
        // Önce bellek içi cache ile mesafe hesaplanır: market yakınında
        // değilken Firestore'a hiç okuma yapılmaz.
        final markets = await loadMarkets();
        if (isStale()) return;
        if (markets.isEmpty) return;

        double minDistance = double.infinity;
        _Market? closestMarket;

        for (final market in markets) {
          final dist = Geolocator.distanceBetween(
            position.latitude,
            position.longitude,
            market.lat,
            market.lng,
          );
          if (dist < minDistance) {
            minDistance = dist;
            closestMarket = market;
          }
        }

        if (closestMarket == null || minDistance >= _nearMarketRadiusMeters) {
          return;
        }

        final now = DateTime.now();
        final lastNotified = lastNotifiedByMarket[closestMarket.id];
        if (lastNotified != null &&
            now.difference(lastNotified) < _marketCooldown) {
          return;
        }

        final communityIds = await loadCommunityIds();
        if (isStale()) return;
        if (!await hasMissingMarketItems(communityIds)) return;
        if (isStale()) return;

        const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
          'market_alert_channel',
          'Market Uyarıları',
          importance: Importance.max,
          priority: Priority.high,
        );
        const NotificationDetails details = NotificationDetails(android: androidDetails);

        await localNotifications.show(
          _nextNotificationId(),
          '🛒 ${closestMarket.name} Yakınında!',
          'Eksikleri almayı unutma!',
          details,
        );
        lastNotifiedByMarket[closestMarket.id] = now;
      } catch (e) {
        debugPrint('Arka plan servisi: konum/market kontrolü hatası: $e');
      }
    },
    onError: (Object error, StackTrace stackTrace) {
      debugPrint('Arka plan servisi: konum dinleme hatası: $error');
    },
  );
}
