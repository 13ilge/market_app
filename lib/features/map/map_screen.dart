import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../repositories/catalog_repository.dart';

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  GoogleMapController? _mapController;
  final Set<Marker> _markers = {};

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
              snippet: "Markete gitmek için tıkla",
            ),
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
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    if (permission == LocationPermission.deniedForever) return;

    // Konumu al
    final position = await Geolocator.getCurrentPosition();

    // Kamerayı oraya kaydır
    _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: LatLng(position.latitude, position.longitude),
          zoom: 15,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GoogleMap(
        initialCameraPosition: _initialPosition, // Malatya ile başla
        markers: _markers, // Yüklediğimiz iğneler
        myLocationEnabled: true, // Mavi nokta (Benim konumum)
        myLocationButtonEnabled: true, // Konumuma git butonu
        mapType: MapType.normal,
        onMapCreated: (GoogleMapController controller) {
          _mapController = controller;
        },
      ),
      // Sağ altta bir "Yenile" butonu (olur da yüklenmezse diye)
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          _loadMarkets();
          // Kamerayı tekrar Malatya'ya çek
          _mapController?.animateCamera(
            CameraUpdate.newCameraPosition(_initialPosition),
          );
        },
        child: const Icon(Icons.refresh),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
    );
  }
}
