import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/preferences.dart';
import '../data/notifications_api.dart';
import '../data/push_service.dart';

class NotificationsState {
  const NotificationsState({required this.enabled, this.busy = false});

  final bool enabled;
  final bool busy;
}

/// Owns the push notifications setting, permission prompt and device
/// registration. The FID is sent to the TaskMasta backend so it can target
/// this installation.
class NotificationsController extends Notifier<NotificationsState> {
  @override
  NotificationsState build() {
    final enabled = ref.watch(appPreferencesProvider).notificationsEnabled;
    if (enabled) {
      Future.microtask(_startIfEnabled);
    }
    return NotificationsState(enabled: enabled);
  }

  Future<void> _startIfEnabled() async {
    final service = ref.read(pushServiceProvider);
    if (!service.available) return;
    try {
      await service.start(_registerFid);
      final fid = service.fid;
      if (fid != null) await _registerFid(fid);
    } catch (_) {
      // The user can still toggle notifications off and on again.
    }
  }

  Future<void> _registerFid(String fid) async {
    await ref.read(appPreferencesProvider).setLastFid(fid);
    if (!state.enabled) return;
    try {
      await ref.read(notificationsApiProvider).register(fid);
    } catch (_) {
      // Retried next launch or when the FID is refreshed.
    }
  }

  /// Enables or disables push notifications. Returns an error message on
  /// failure (for a snackbar), or null when the change succeeded.
  Future<String?> setEnabled(bool enabled) async {
    if (state.busy || state.enabled == enabled) return null;
    final prefs = ref.read(appPreferencesProvider);
    final service = ref.read(pushServiceProvider);

    if (enabled) {
      if (!service.available) {
        return 'Push notifications need Firebase, which is not available on this device.';
      }
      state = const NotificationsState(enabled: false, busy: true);
      try {
        final granted = await service.requestPermission();
        if (!granted) {
          state = const NotificationsState(enabled: false);
          return 'Notifications are blocked. Allow them in your device settings.';
        }
        await prefs.setNotificationsEnabled(true);
        state = const NotificationsState(enabled: true, busy: true);
        await service.start(_registerFid);
        final fid = service.fid;
        if (fid != null) await _registerFid(fid);
        state = const NotificationsState(enabled: true);
        return null;
      } catch (error) {
        await prefs.setNotificationsEnabled(false);
        try {
          await service.stop();
        } catch (_) {}
        state = const NotificationsState(enabled: false);
        return 'Could not enable push notifications: $error';
      }
    }

    state = const NotificationsState(enabled: false, busy: true);
    final fid = service.fid ?? prefs.lastFid;
    try {
      await service.stop();
      if (fid != null && fid.isNotEmpty) {
        await ref.read(notificationsApiProvider).unregister(fid);
      }
    } catch (_) {
      // Even if the server cannot be reached, the local FID is unregistered.
    }
    await prefs.setNotificationsEnabled(false);
    await prefs.setLastFid(null);
    state = const NotificationsState(enabled: false);
    return null;
  }

  /// Asks the backend to push a test notification to the registered devices.
  Future<String> sendTest() async {
    final api = ref.read(notificationsApiProvider);
    final fid =
        ref.read(pushServiceProvider).fid ??
        ref.read(appPreferencesProvider).lastFid;
    try {
      // The backend keeps devices in memory, so make sure it knows this one.
      if (fid != null && fid.isNotEmpty) {
        await api.register(fid);
      }
      return await api.sendTest();
    } on NotificationsException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not send the test notification.';
    }
  }
}

final notificationsControllerProvider =
    NotifierProvider<NotificationsController, NotificationsState>(
      NotificationsController.new,
    );
