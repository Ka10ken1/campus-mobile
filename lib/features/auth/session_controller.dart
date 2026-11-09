import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../profile/profile_repository.dart';
import '../profile/user_info.dart';
import '../notifications/push_providers.dart';
import 'auth_repository.dart';
import 'google_sign_in_service.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider), ref.watch(tokenStorageProvider)),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(apiClientProvider)),
);

final googleSignInServiceProvider = Provider<GoogleSignInService>((ref) => GoogleSignInService());

/// The signed-in user, or null when signed out. Loading/error mean the session could not be restored yet.
final sessionProvider = AsyncNotifierProvider<SessionController, UserInfo?>(SessionController.new);

class SessionController extends AsyncNotifier<UserInfo?> {
  @override
  Future<UserInfo?> build() async {
    final expired = ref.watch(apiClientProvider).sessionExpired.listen((_) => state = const AsyncData(null));

    ref.onDispose(expired.cancel);

    if (!await ref.read(authRepositoryProvider).restoreSession()) return null;

    return ref.read(profileRepositoryProvider).getUserInfo();
  }

  /// Errors are thrown to the caller so the sign-in screen can show them.
  Future<void> _signInWithIdToken(String idToken) async {
    await ref.read(authRepositoryProvider).loginWithGoogle(idToken);

    state = AsyncData(await ref.read(profileRepositoryProvider).getUserInfo());
  }

  Future<void> signInWithGoogle() async {
    final idToken = await ref.read(googleSignInServiceProvider).signIn();

    await _signInWithIdToken(idToken);
  }

  /// Re-fetches the user, e.g. after onboarding changes their enrollment.
  Future<void> reload() async {
    state = AsyncData(await ref.read(profileRepositoryProvider).getUserInfo());
  }

  /// Replaces the user with a fresher copy the API returned, e.g. after a profile edit.
  void setUser(UserInfo user) => state = AsyncData(user);

  /// Hides the account until the user signs in again. The API revokes its sessions.
  Future<void> deactivateAccount() async {
    await ref.read(profileRepositoryProvider).deactivateAccount();
    await signOut();
  }

  /// Deletes the account for good; signing in again creates a new one. The API revokes its sessions.
  Future<void> deleteAccount() async {
    await ref.read(profileRepositoryProvider).deleteAccount();
    await signOut();
  }

  Future<void> signOut() async {
    await ref.read(pushServiceProvider).unregister();
    await ref.read(authRepositoryProvider).logout();
    await ref.read(googleSignInServiceProvider).signOut();

    state = const AsyncData(null);
  }
}
