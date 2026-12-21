import 'package:flutter/material.dart';

import 'app.dart';

/// Profile / settings page. UI only — no backend logic is wired up.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final app = context.findAncestorStateOfType<TaskMastaAppState>();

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
              child: const Icon(Icons.person, size: 42),
            ),
            const SizedBox(height: 12),
            Text(
              'Alex Doe',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'alex@example.com',
              style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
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
                  ListTile(
                    leading: Icon(dark ? Icons.dark_mode : Icons.light_mode),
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
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.logout, color: scheme.error),
                    title: Text('Logout', style: TextStyle(color: scheme.error)),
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
                  ListTile(
                    title: const Text('Version'),
                    trailing: const Text('1.0.0'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
