import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // Veritabanı için şart

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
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
    _loadMarketsFromFirestore(); // Ekran açılınca verileri çek
    _determinePosition(); // Kullanıcının konumunu bul
  }

   
  Future<void> _loadMarketsFromFirestore() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('markets')
          .get();

      final Set<Marker> newMarkers = {};

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final String name = data['name'] ?? 'Market';
        final double lat = data['lat'] ?? 0.0;
        final double lng = data['lng'] ?? 0.0;

        newMarkers.add(
          Marker(
            markerId: MarkerId(doc.id), // Benzersiz 
            position: LatLng(lat, lng),
            infoWindow: InfoWindow(
              title: name,
              snippet: "Markete gitmek için tıkla",
            ),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueRed,
            ), // Kırmızı İğne
          ),
        );
      }

      // Haritayı güncelle
      if (mounted) {
        setState(() {
          _markers.addAll(newMarkers);
        });
      }

      print("${newMarkers.length} market haritaya eklendi.");
    } catch (e) {
      print("Marketler yüklenirken hata: $e");
    }
  }

  // KULLANICI KONUMUNU BULMA VE ORAYA GİTME
  Future<void> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    if (permission == LocationPermission.deniedForever) return;

    // Konumu al
    Position position = await Geolocator.getCurrentPosition();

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
          _loadMarketsFromFirestore();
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
