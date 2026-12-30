import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/community.dart';
import '../models/community_member.dart';
import '../repositories/community_repository.dart';
import 'auth_provider.dart';

final myMembershipsProvider =
    StreamProvider.autoDispose<List<CommunityMember>>((ref) {
  final uid = ref.watch(
    authStateChangesProvider.select((asyncUser) => asyncUser.valueOrNull?.uid),
  );
  if (uid == null) {
    return Stream.value(const <CommunityMember>[]);
  }
  return ref.watch(communityRepositoryProvider).watchMyMemberships(uid);
});

final communityProvider =
    StreamProvider.autoDispose.family<Community?, String>((ref, communityId) {
  return ref.watch(communityRepositoryProvider).watchCommunity(communityId);
});

final communityMembersProvider = StreamProvider.autoDispose
    .family<List<CommunityMember>, String>((ref, communityId) {
  return ref.watch(communityRepositoryProvider).watchMembers(communityId);
});
