import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../profile/data/profile_repository.dart';
import '../../shared/models/user.dart';
import '../notifications/push_providers.dart';
import 'data/auth_repository.dart';
import 'data/google_sign_in_service.dart';
import 'data/session_cache.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider), ref.watch(tokenStorageProvider)),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(apiClientProvider)),
);

final sessionCacheProvider = Provider<SessionCache>((ref) => SessionCache());

final googleSignInServiceProvider = Provider<GoogleSignInService>((ref) => GoogleSignInService());

/// The signed-in user, or null when signed out. Loading/error mean the session could not be restored yet.
final sessionProvider = AsyncNotifierProvider<SessionController, UserInfo?>(SessionController.new);

class SessionController extends AsyncNotifier<UserInfo?> {
  @override
  Future<UserInfo?> build() async {
    final expired = ref.watch(apiClientProvider).sessionExpired.listen((_) => _signedOut());

    ref.onDispose(expired.cancel);

    final cache = ref.read(sessionCacheProvider);
    final (cached, refreshToken) = await (cache.read(), ref.read(tokenStorageProvider).readRefreshToken()).wait;

    if (cached != null && refreshToken != null) {
      unawaited(_revalidate());
      return cached;
    }

    if (!await ref.read(authRepositoryProvider).restoreSession()) {
      await cache.clear();
      return null;
    }

    return _fetchUser();
  }

  /// Refreshes the session behind a cached user. Offline, the cached user stays and requests retry on their own.
  Future<void> _revalidate() async {
    try {
      final restored = await ref.read(authRepositoryProvider).restoreSession();

      if (!ref.mounted) return;

      if (!restored) {
        await _signedOut();
        return;
      }

      final user = await _fetchUser();

      if (ref.mounted) state = AsyncData(user);
    } catch (_) {}
  }

  Future<UserInfo> _fetchUser() async {
    final user = await ref.read(profileRepositoryProvider).getUserInfo();

    await ref.read(sessionCacheProvider).save(user);

    return user;
  }

  Future<void> _signedOut() async {
    state = const AsyncData(null);
    await ref.read(sessionCacheProvider).clear();
  }

  /// Errors are thrown to the caller so the sign-in screen can show them.
  Future<void> _signInWithIdToken(String idToken) async {
    await ref.read(authRepositoryProvider).loginWithGoogle(idToken);

    state = AsyncData(await _fetchUser());
  }

  Future<void> signInWithGoogle() async {
    final idToken = await ref.read(googleSignInServiceProvider).signIn();

    await _signInWithIdToken(idToken);
  }

  /// Re-fetches the user, e.g. after onboarding changes their enrollment.
  Future<void> reload() async {
    state = AsyncData(await _fetchUser());
  }

  /// Replaces the user with a fresher copy the API returned, e.g. after a profile edit.
  void setUser(UserInfo user) {
    state = AsyncData(user);
    ref.read(sessionCacheProvider).save(user).ignore();
  }

  /// Hides the account until the user signs in again. The API revokes its sessions.
  Future<void> deactivateAccount() async {
    await ref.read(profileRepositoryProvider).deactivateAccount();
    await signOut();
  }

  /// Deletes the account; signing in within 30 days restores it, after that it is erased. The API revokes its sessions.
  Future<void> deleteAccount() async {
    await ref.read(profileRepositoryProvider).deleteAccount();
    await signOut();
  }

  Future<void> signOut() async {
    await ref.read(pushServiceProvider).unregister();
    await ref.read(authRepositoryProvider).logout();
    await ref.read(googleSignInServiceProvider).signOut();

    await _signedOut();
  }
}
