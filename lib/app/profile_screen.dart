import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/auth_sheet.dart';
import '../features/export/application/export_providers.dart';
import '../features/notifications/application/notifications_controller.dart';
import '../features/sync/application/sync_providers.dart';
import 'theme_controller.dart';

/// Profile / settings page. Theme is live; account and sync use Firebase.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final themeMode = ref.watch(themeModeProvider);
    final notifications = ref.watch(notificationsControllerProvider);
    final auth = ref.watch(authControllerProvider);
    final sync = ref.watch(syncControllerProvider);
    final user = auth.user;

    final name = user == null
        ? 'Not signed in'
        : (user.displayName?.trim().isNotEmpty == true
              ? user.displayName!
              : user.email?.split('@').first ?? 'TaskMasta user');
    final subtitle = user?.email ?? 'Sign in to sync your tasks';

    return Scaffold(
      appBar: AppBar(title: const Text('Profile'), leading: const BackButton()),
      body: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          children: [
            const SizedBox(height: 24),
            CircleAvatar(
              radius: 36,
              backgroundColor: scheme.surfaceContainerHighest,
              child: user == null
                  ? const Icon(Icons.person, size: 42)
                  : Text(
                      name.isEmpty ? '?' : name[0].toUpperCase(),
                      style: theme.textTheme.headlineMedium,
                    ),
            ),
            const SizedBox(height: 12),
            Text(
              name,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 28),
            Expanded(
              child: ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Account',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (user == null)
                    ListTile(
                      leading: const Icon(Icons.login),
                      title: const Text('Sign in'),
                      subtitle: const Text('Sync your tasks across devices'),
                      onTap: () => showAuthSheet(context),
                    )
                  else ...[
                    ListTile(
                      leading: const Icon(Icons.cloud_sync_outlined),
                      title: const Text('Cloud sync'),
                      subtitle: Text(_syncLabel(sync)),
                      trailing: sync.syncing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : IconButton(
                              tooltip: 'Sync now',
                              icon: const Icon(Icons.refresh),
                              onPressed: () => ref
                                  .read(syncControllerProvider.notifier)
                                  .syncNow(),
                            ),
                      onTap: sync.syncing
                          ? null
                          : () => ref
                                .read(syncControllerProvider.notifier)
                                .syncNow(),
                    ),
                    ListTile(
                      leading: Icon(Icons.logout, color: scheme.error),
                      title: Text(
                        'Logout',
                        style: TextStyle(color: scheme.error),
                      ),
                      onTap: () =>
                          ref.read(authControllerProvider.notifier).signOut(),
                    ),
                  ],
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Preferences',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ListTile(
                    leading: Icon(_themeIcon(themeMode)),
                    title: const Text('Theme'),
                    subtitle: Text(_themeSubtitle(themeMode)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _pickThemeMode(context, ref, themeMode),
                  ),
                  ListTile(
                    leading: Icon(
                      notifications.enabled
                          ? Icons.notifications_active_outlined
                          : Icons.notifications_off_outlined,
                    ),
                    title: const Text('Push notifications'),
                    subtitle: Text(
                      notifications.busy
                          ? 'Updating…'
                          : notifications.enabled
                          ? 'On — alerts for updates from TaskMasta'
                          : 'Off — enable to receive alerts on this device',
                    ),
                    trailing: Switch(
                      value: notifications.enabled,
                      onChanged: notifications.busy
                          ? null
                          : (value) =>
                                _toggleNotifications(context, ref, value),
                    ),
                    onTap: notifications.busy
                        ? null
                        : () => _toggleNotifications(
                            context,
                            ref,
                            !notifications.enabled,
                          ),
                  ),
                  if (notifications.enabled)
                    ListTile(
                      leading: const Icon(Icons.notifications_active),
                      title: const Text('Send test notification'),
                      subtitle: const Text(
                        'Check that push notifications reach this device',
                      ),
                      onTap: () => _sendTestNotification(context, ref),
                    ),
                  ListTile(
                    leading: const Icon(Icons.storage),
                    title: const Text('Data'),
                    subtitle: const Text(
                      'Export tasks, notes and chat as JSON',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _exportData(context, ref),
                  ),
                  const SizedBox(height: 28),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'About',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const ListTile(
                    title: Text('Version'),
                    trailing: Text('1.0.0'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportData(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final json = await ref.read(dataExportServiceProvider).buildJson();
      final dir = await getTemporaryDirectory();
      final stamp = DateFormat('yyyyMMdd-HHmmss').format(DateTime.now());
      final file = File('${dir.path}/taskmasta-export-$stamp.json');
      await file.writeAsString(json);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          subject: 'TaskMasta data export',
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not export data: $e')),
      );
    }
  }

  IconData _themeIcon(ThemeMode mode) => switch (mode) {
    ThemeMode.system => Icons.brightness_auto,
    ThemeMode.light => Icons.light_mode,
    ThemeMode.dark => Icons.dark_mode,
  };

  String _themeLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'System default',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };

  String _themeSubtitle(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Follows your device setting',
    ThemeMode.light => 'Light theme',
    ThemeMode.dark => 'Dark theme',
  };

  Future<void> _pickThemeMode(
    BuildContext context,
    WidgetRef ref,
    ThemeMode current,
  ) async {
    final selected = await showModalBottomSheet<ThemeMode>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Theme',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),
            ),
            for (final mode in ThemeMode.values)
              ListTile(
                leading: Icon(_themeIcon(mode)),
                title: Text(_themeLabel(mode)),
                trailing: mode == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, mode),
              ),
          ],
        ),
      ),
    );
    if (selected != null) {
      await ref.read(themeModeProvider.notifier).setMode(selected);
    }
  }

  Future<void> _toggleNotifications(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await ref
        .read(notificationsControllerProvider.notifier)
        .setEnabled(enabled);
    if (error != null && context.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _sendTestNotification(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await ref
        .read(notificationsControllerProvider.notifier)
        .sendTest();
    if (context.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String _syncLabel(SyncState sync) {
    if (sync.syncing) return 'Syncing…';
    if (sync.error != null) return sync.error!;
    final last = sync.lastSyncedAt;
    if (last == null) return 'Not synced yet';
    return 'Last synced ${DateFormat('d MMM, HH:mm').format(last)}';
  }
}
