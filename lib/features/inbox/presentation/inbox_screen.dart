import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/widgets/common.dart';
import '../../assistant/presentation/interpret_sheet.dart';
import '../application/inbox_providers.dart';
import '../data/inbox_table.dart';
import 'note_editor.dart';

class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(inboxProvider);
    return ListView(
      padding: pagePadding,
      children: [
        const ScreenHeader('Inbox', 'Capture first, organise later.'),
        FilledButton(
          onPressed: () => openNoteEditor(context),
          child: const Text('New note'),
        ),
        const SizedBox(height: 12),
        ...items.when(
          loading: () => [const Center(child: CircularProgressIndicator())],
          error: (e, _) => [EmptyState('Could not load your notes.\n$e')],
          data: (notes) => notes.isEmpty
              ? [
                  const EmptyState(
                    'Your inbox is empty. Capture a thought to get started.',
                  ),
                ]
              : [for (final n in notes) _NoteCard(n, key: ValueKey(n.id))],
        ),
      ],
    );
  }
}

class _NoteCard extends ConsumerWidget {
  const _NoteCard(this.note, {super.key});

  final InboxItem note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.read(inboxRepositoryProvider);
    Widget action(IconData icon, String label, VoidCallback onPressed) =>
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Tooltip(
              message: label,
              child: OutlinedButton(
                onPressed: onPressed,
                child: Icon(icon, size: 18),
              ),
            ),
          ),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(note.content),
            const SizedBox(height: 4),
            Text(
              DateFormat('d MMM yyyy').format(note.createdAt),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const Divider(),
            Row(
              children: [
                action(
                  Icons.edit_outlined,
                  'Edit',
                  () => openNoteEditor(context, note: note),
                ),
                action(
                  Icons.auto_awesome,
                  'Suggest tasks with AI',
                  () => openInterpretSheet(context, note),
                ),
                action(
                  Icons.check,
                  'Mark processed',
                  () => repository.setStatus(note.id, InboxStatus.processed),
                ),
                action(Icons.archive_outlined, 'Archive', () async {
                  if (await confirm(context, 'Archive this note?', 'Archive')) {
                    await repository.setStatus(note.id, InboxStatus.archived);
                  }
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
