import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/cloud_sync_service.dart';
import '../cloud/firebase_bootstrap.dart';
import 'app_providers.dart';
import 'sync_hooks.dart';

final firebaseReadyProvider = FutureProvider<bool>((ref) async {
  return FirebaseBootstrap.ensureInitialized();
});

final cloudSyncServiceProvider = FutureProvider<CloudSyncService>((ref) async {
  final db = await ref.watch(databaseProvider.future);
  await ref.watch(firebaseReadyProvider.future);
  return CloudSyncService(db);
});

/// Session email while Firebase Auth is pending real SDK wiring.
final cloudSessionEmailProvider = StateProvider<String?>((ref) => null);

final cloudUiProvider =
    StateNotifierProvider<CloudUiNotifier, CloudSyncSnapshot>((ref) {
      return CloudUiNotifier(ref);
    });

class CloudUiNotifier extends StateNotifier<CloudSyncSnapshot> {
  CloudUiNotifier(this._ref)
    : super(
        CloudSyncSnapshot(
          status: FirebaseBootstrap.isConfigured
              ? CloudSyncStatus.signedOut
              : CloudSyncStatus.needsConfig,
          message: FirebaseBootstrap.isConfigured
              ? null
              : FirebaseBootstrap.lastError,
        ),
      ) {
    onLocalDataChanged = pushAfterLocalChange;
    _boot();
  }

  final Ref _ref;

  Future<void> _boot() async {
    await _ref.read(firebaseReadyProvider.future);
    final email = _ref.read(cloudSessionEmailProvider);
    if (!FirebaseBootstrap.isConfigured) {
      state = state.copyWith(
        status: CloudSyncStatus.needsConfig,
        message: FirebaseBootstrap.lastError,
      );
      return;
    }
    if (email == null || email.isEmpty) {
      state = state.copyWith(status: CloudSyncStatus.signedOut);
    } else {
      state = state.copyWith(status: CloudSyncStatus.synced, email: email);
    }
  }

  Future<String?> signIn(String email, String password) async {
    await _ref.read(firebaseReadyProvider.future);
    if (!FirebaseBootstrap.isConfigured) {
      return FirebaseBootstrap.lastError ??
          'Configure o Firebase em App setup primeiro.';
    }
    if (password.length < 6) {
      return 'Use uma senha com pelo menos 6 caracteres.';
    }
    // Real Auth is enabled right after App setup attaches the Firebase project.
    return 'Quase lá: termine a ligação do Firebase neste projeto e peça para ativar o login. Até lá o ponto continua neste aparelho.';
  }

  Future<String?> register(String email, String password) =>
      signIn(email, password);

  Future<void> signOut() async {
    _ref.read(cloudSessionEmailProvider.notifier).state = null;
    state = state.copyWith(
      status: FirebaseBootstrap.isConfigured
          ? CloudSyncStatus.signedOut
          : CloudSyncStatus.needsConfig,
      email: '',
      clearMessage: true,
    );
  }

  Future<void> syncNow({bool quiet = false}) async {
    if (!FirebaseBootstrap.isConfigured) {
      state = state.copyWith(
        status: CloudSyncStatus.needsConfig,
        message: FirebaseBootstrap.lastError,
      );
      return;
    }
    state = state.copyWith(
      status: CloudSyncStatus.error,
      message:
          'Sincronização libera assim que o Firebase Auth e o Firestore forem ativados neste projeto.',
    );
  }

  Future<void> pushAfterLocalChange() async {
    // No-op until Firestore client is live; local DB remains source of truth.
  }

  @override
  void dispose() {
    if (onLocalDataChanged == pushAfterLocalChange) {
      onLocalDataChanged = null;
    }
    super.dispose();
  }
}
