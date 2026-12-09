import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../admin/admin_repository.dart';
import '../admin/app_user.dart';

final adminRepositoryProvider = FutureProvider<AdminRepository>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return AdminRepository(prefs);
});

final sessionUserProvider =
    StateNotifierProvider<SessionUserNotifier, AsyncValue<AppUser?>>((ref) {
      return SessionUserNotifier(ref);
    });

class SessionUserNotifier extends StateNotifier<AsyncValue<AppUser?>> {
  SessionUserNotifier(this._ref) : super(const AsyncValue.loading()) {
    initialLoad = reload();
  }

  late final Future<void> initialLoad;
  final Ref _ref;

  Future<void> reload() async {
    state = const AsyncValue.loading();
    try {
      final repo = await _ref.read(adminRepositoryProvider.future);
      final current = repo.currentUser();
      if (current != null && current.canUseApp) {
        await repo.touchLastSeen(current.id);
      }
      state = AsyncValue.data(repo.currentUser());
      _ref.invalidate(adminUsersProvider);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<String?> claimPrincipal({
    required String email,
    required String displayName,
    required String password,
  }) async {
    final repo = await _ref.read(adminRepositoryProvider.future);
    final err = await repo.claimPrincipal(
      email: email,
      displayName: displayName,
      password: password,
    );
    await reload();
    return err;
  }

  Future<String?> register({
    required String email,
    required String displayName,
    required String password,
    required String inviteCode,
  }) async {
    final repo = await _ref.read(adminRepositoryProvider.future);
    final err = await repo.register(
      email: email,
      displayName: displayName,
      password: password,
      inviteCode: inviteCode,
    );
    await reload();
    return err;
  }

  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    final repo = await _ref.read(adminRepositoryProvider.future);
    final err = await repo.signIn(email: email, password: password);
    await reload();
    return err;
  }

  Future<void> signOut() async {
    final repo = await _ref.read(adminRepositoryProvider.future);
    await repo.signOut();
    await reload();
  }

  Future<String?> setStatus(String userId, AppUserStatus status) async {
    final repo = await _ref.read(adminRepositoryProvider.future);
    final err = await repo.setStatus(userId, status);
    await reload();
    _ref.invalidate(adminUsersProvider);
    return err;
  }

  Future<String?> setRole(String userId, AppUserRole role) async {
    final repo = await _ref.read(adminRepositoryProvider.future);
    final err = await repo.setRole(userId, role);
    await reload();
    _ref.invalidate(adminUsersProvider);
    return err;
  }

  Future<String?> removeUser(String userId) async {
    final repo = await _ref.read(adminRepositoryProvider.future);
    final err = await repo.removeUser(userId);
    await reload();
    _ref.invalidate(adminUsersProvider);
    return err;
  }

  Future<String> rotateInvite() async {
    final repo = await _ref.read(adminRepositoryProvider.future);
    final code = await repo.rotateInviteCode();
    _ref.invalidate(inviteCodeProvider);
    return code;
  }
}

final adminUsersProvider = FutureProvider<List<AppUser>>((ref) async {
  final repo = await ref.watch(adminRepositoryProvider.future);
  ref.watch(sessionUserProvider);
  return repo.readUsers();
});

final inviteCodeProvider = FutureProvider<String>((ref) async {
  final repo = await ref.watch(adminRepositoryProvider.future);
  ref.watch(sessionUserProvider);
  return repo.ensureInviteCode();
});

final hasPrincipalProvider = FutureProvider<bool>((ref) async {
  final repo = await ref.watch(adminRepositoryProvider.future);
  ref.watch(sessionUserProvider);
  return repo.hasPrincipal;
});
