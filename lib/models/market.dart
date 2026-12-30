class Market {
  const Market({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
  });

  final String id;
  final String name;
  final double lat;
  final double lng;

  factory Market.fromMap(Map<String, dynamic> map, String id) {
    return Market(
      id: id,
      name: map['name'] is String ? map['name'] as String : 'Market',
      lat: (map['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (map['lng'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
