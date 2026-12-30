class UserProfile {
  const UserProfile({
    this.fullName,
    this.name,
    this.email,
    this.photoUrl,
    this.photo64,
  });

  final String? fullName;
  final String? name;
  final String? email;
  final String? photoUrl;
  final String? photo64;

  /// `full_name` öncelikli, boşsa `name` fallback'i.
  String? get displayName {
    if (fullName != null && fullName!.isNotEmpty) return fullName;
    if (name != null && name!.isNotEmpty) return name;
    return null;
  }

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      fullName: map['full_name'] is String ? map['full_name'] as String : null,
      name: map['name'] is String ? map['name'] as String : null,
      email: map['email'] is String ? map['email'] as String : null,
      photoUrl: map['photoUrl'] is String ? map['photoUrl'] as String : null,
      photo64: map['photo_64'] is String ? map['photo_64'] as String : null,
    );
  }
}
