import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/auth_sheet.dart';
import '../features/sync/application/sync_providers.dart';
import 'app.dart';

/// Profile / settings page. Theme is live; account and sync use Firebase.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final app = context.findAncestorStateOfType<TaskMastaAppState>();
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
                  ListTile(
                    leading: Icon(
                      dark ? Icons.dark_mode : Icons.light_mode,
                    ),
                    title: const Text('Theme'),
                    subtitle: Text(dark ? 'Dark theme' : 'Light theme'),
                    trailing: Switch(
                      value: dark,
                      onChanged: (_) => app?.toggleTheme(),
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.storage),
                    title: const Text('Data'),
                    subtitle: const Text('Export and import your data'),
                    onTap: () {}, // UI only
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

  String _syncLabel(SyncState sync) {
    if (sync.syncing) return 'Syncing…';
    if (sync.error != null) return sync.error!;
    final last = sync.lastSyncedAt;
    if (last == null) return 'Not synced yet';
    return 'Last synced ${DateFormat('d MMM, HH:mm').format(last)}';
  }
}
