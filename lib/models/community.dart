class Community {
  const Community({
    required this.id,
    required this.name,
    required this.joinCode,
    required this.createdBy,
  });

  final String id;
  final String name;
  final String joinCode;
  final String createdBy;

  factory Community.fromMap(Map<String, dynamic> map, String id) {
    return Community(
      id: id,
      name: map['name'] is String ? map['name'] as String : '',
      joinCode: map['join_code'] is String ? map['join_code'] as String : '',
      createdBy: map['created_by'] is String ? map['created_by'] as String : '',
    );
  }
}
