import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/firebase.dart';
import '../../auth/application/auth_controller.dart';
import '../../inbox/application/inbox_providers.dart';
import '../../tasks/application/task_providers.dart';
import '../data/cloud_sync_service.dart';
import '../data/sync_backend.dart';

final syncBackendProvider = Provider<SyncBackend?>((ref) {
  final storage = ref.watch(firebaseStorageProvider);
  return storage == null ? null : FirebaseStorageBackend(storage);
});

final cloudSyncServiceProvider = Provider<CloudSyncService?>((ref) {
  final backend = ref.watch(syncBackendProvider);
  if (backend == null) return null;
  return CloudSyncService(ref.watch(databaseProvider), backend);
});

class SyncState {
  const SyncState({this.syncing = false, this.lastSyncedAt, this.error});

  final bool syncing;
  final DateTime? lastSyncedAt;
  final String? error;
}

class SyncController extends Notifier<SyncState> {
  Timer? _debounce;
  bool _queued = false;

  @override
  SyncState build() {
    ref.onDispose(() => _debounce?.cancel());
    return const SyncState();
  }

  /// Syncs after a short pause, so a burst of edits becomes one upload.
  void scheduleSync() {
    if (ref.read(authControllerProvider).user == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), syncNow);
  }

  Future<void> syncNow() async {
    _debounce?.cancel();
    final user = ref.read(authControllerProvider).user;
    if (user == null) {
      state = const SyncState(error: 'Sign in to sync your tasks.');
      return;
    }
    final service = ref.read(cloudSyncServiceProvider);
    if (service == null) {
      state = const SyncState(error: 'Cloud sync is not available.');
      return;
    }
    if (state.syncing) {
      _queued = true;
      return;
    }
    state = SyncState(syncing: true, lastSyncedAt: state.lastSyncedAt);
    try {
      await service.sync(user.uid);
      state = SyncState(lastSyncedAt: DateTime.now());
    } catch (e) {
      state = SyncState(lastSyncedAt: state.lastSyncedAt, error: '$e');
    } finally {
      if (_queued) {
        _queued = false;
        unawaited(syncNow());
      }
    }
  }

  void reset() {
    _debounce?.cancel();
    _queued = false;
    state = const SyncState();
  }
}

final syncControllerProvider =
    NotifierProvider<SyncController, SyncState>(SyncController.new);

/// Pulls on sign-in and pushes local edits shortly after they happen.
/// Watched once from the home shell.
final syncSchedulerProvider = Provider<void>((ref) {
  ref.listen(
    authControllerProvider,
    (previous, next) {
      final previousUid = previous?.user?.uid;
      final uid = next.user?.uid;
      if (uid != null && uid != previousUid) {
        unawaited(ref.read(syncControllerProvider.notifier).syncNow());
      } else if (uid == null && previousUid != null) {
        ref.read(syncControllerProvider.notifier).reset();
      }
    },
    fireImmediately: true,
  );

  ref.listen(tasksProvider, (_, _) {
    ref.read(syncControllerProvider.notifier).scheduleSync();
  });
  ref.listen(inboxProvider, (_, _) {
    ref.read(syncControllerProvider.notifier).scheduleSync();
  });
});
