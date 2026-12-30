class CommunityMember {
  const CommunityMember({
    required this.docId,
    required this.userId,
    required this.email,
    required this.fullName,
    required this.communityId,
    required this.communityName,
    required this.role,
  });

  final String docId;
  final String userId;
  final String email;
  final String fullName;
  final String communityId;
  final String communityName;
  final String role;

  String get displayName {
    if (fullName.isNotEmpty) return fullName;
    if (email.isNotEmpty) return email;
    return 'İsimsiz';
  }

  factory CommunityMember.fromMap(Map<String, dynamic> map, String docId) {
    return CommunityMember(
      docId: docId,
      userId: map['user_id'] is String ? map['user_id'] as String : '',
      email: map['email'] is String ? map['email'] as String : '',
      fullName: map['full_name'] is String ? map['full_name'] as String : '',
      communityId:
          map['community_id'] is String ? map['community_id'] as String : '',
      communityName: map['community_name'] is String
          ? map['community_name'] as String
          : '',
      role: map['role'] is String ? map['role'] as String : 'member',
    );
  }
}
