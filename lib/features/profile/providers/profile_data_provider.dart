// -----------------------------------------------------------------------------
// profile_data_provider.dart
// -----------------------------------------------------------------------------
// Reads a user's saved profile from Firestore `users/{uid}`.
// profileDataProvider is the signed-in user. userProfileProvider reads any
// player, so lobby seats, friend rows, and game cards can show that person's
// photo after they save one.
// -----------------------------------------------------------------------------

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socialdeck/shared/providers/auth_state_provider.dart';
import 'package:socialdeck/features/login/data/firebase_login_repository.dart';
import '../domain/profile_data_state.dart';

/// Profile document for [uid]. Null when the document is missing or the read fails.
final userProfileProvider = FutureProvider.family<ProfileDataState?, String>((
  ref,
  uid,
) async {
  try {
    final profileMap = await FirebaseLoginRepository().getUserProfileData(uid);
    if (profileMap == null) return null;
    return ProfileDataState.fromMap(profileMap);
  } catch (_) {
    return null;
  }
});

/// The signed-in user's profile. Throws when nobody is signed in or the
/// document is missing, which is the contract the profile page already uses.
final profileDataProvider = FutureProvider<ProfileDataState>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    throw Exception('User not logged in');
  }

  final profile = await ref.watch(userProfileProvider(user.uid).future);
  if (profile == null) {
    throw Exception('No profile data found for user');
  }
  return profile;
});
