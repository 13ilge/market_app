import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../models/market.dart';
import '../../repositories/catalog_repository.dart';
import 'market_info_sheet.dart';

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  GoogleMapController? _mapController;
  final Set<Marker> _markers = {};
  Position? _position;
  bool _hasLocationPermission = false;

  // Başlangıç Kamerası
  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(38.3552, 38.3095), // Malatya Park civarı
    zoom: 13, // Şehir görünümü
  );

  @override
  void initState() {
    super.initState();
    _loadMarkets(); // Ekran açılınca verileri çek
    _determinePosition(); // Kullanıcının konumunu bul
  }

  @override
  void dispose() {
    final controller = _mapController;
    _mapController = null;
    controller?.dispose();
    super.dispose();
  }

  void _moveCameraToPosition(Position position) {
    _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: LatLng(position.latitude, position.longitude),
          zoom: 15,
        ),
      ),
    );
  }

  void _openMarketSheet(Market market) {
    // Konum, marker oluşturulurken değil tıklama anında okunur.
    final position = _position;
    final double? distanceMeters = position == null
        ? null
        : Geolocator.distanceBetween(
            position.latitude,
            position.longitude,
            market.lat,
            market.lng,
          );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => MarketInfoSheet(
        market: market,
        distanceMeters: distanceMeters,
      ),
    );
  }

  Future<void> _loadMarkets() async {
    try {
      final markets = await ref.read(catalogRepositoryProvider).getMarkets();

      final Set<Marker> newMarkers = {};

      for (final market in markets) {
        newMarkers.add(
          Marker(
            markerId: MarkerId(market.id), // Benzersiz
            position: LatLng(market.lat, market.lng),
            infoWindow: InfoWindow(
              title: market.name,
              snippet: "Detaylar için tıkla",
            ),
            onTap: () => _openMarketSheet(market),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueRed,
            ), // Kırmızı iğne
          ),
        );
      }

      // Haritayı güncelle
      if (mounted) {
        setState(() {
          _markers
            ..clear()
            ..addAll(newMarkers);
        });
      }

      debugPrint("${newMarkers.length} market haritaya eklendi.");
    } catch (e) {
      debugPrint("Marketler yüklenirken hata: $e");
    }
  }

  // KULLANICI KONUMUNU BULMA VE ORAYA GİTME
  Future<void> _determinePosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      if (!mounted) return;

      if ((permission == LocationPermission.whileInUse ||
              permission == LocationPermission.always) &&
          !_hasLocationPermission) {
        setState(() => _hasLocationPermission = true);
      }

      // Konumu al
      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;

      setState(() => _position = position);
      _moveCameraToPosition(position);
    } catch (e) {
      debugPrint('Konum alınamadı: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GoogleMap(
        initialCameraPosition: _initialPosition, // Malatya ile başla
        markers: _markers, // Yüklediğimiz iğneler
        myLocationEnabled: _hasLocationPermission, // İzin varsa mavi nokta
        myLocationButtonEnabled: _hasLocationPermission,
        mapToolbarEnabled: true, // Google Maps yerleşik toolbar
        mapType: MapType.normal,
        onMapCreated: (GoogleMapController controller) {
          if (!mounted) {
            controller.dispose();
            return;
          }
          _mapController = controller;
          // Konum harita hazır olmadan önce bulunduysa kamerayı oraya taşı.
          final position = _position;
          if (position != null) {
            _moveCameraToPosition(position);
          }
        },
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Yenile',
        onPressed: () {
          _loadMarkets();
          _determinePosition();
          final position = _position;
          if (position != null) {
            _moveCameraToPosition(position);
          }
        },
        child: const Icon(Icons.refresh),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
    );
  }
}
