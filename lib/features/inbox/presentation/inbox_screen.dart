import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/widgets/common.dart';
import '../../assistant/presentation/interpret_sheet.dart';
import '../application/inbox_providers.dart';
import '../data/inbox_table.dart';
import 'note_editor.dart';

/// Burnt-orange accent / tint from the design (light / derived dark),
/// matching tasks_screen.dart / task_card.dart.
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);
const _tintLight = Color(0xFFFBEEDD);
const _tintDark = Color(0xFF3A2F24);
const _tintTextLight = Color(0xFF7C3E0E);
const _tintTextDark = Color(0xFFE8B07D);
const _iconBgLight = Color(0xFFF2EFE9);
const _iconBgDark = Color(0xFF3E3832);

class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(inboxProvider);
    final itemsValue = items.value;
    final showTopPill =
        !(items is AsyncData<List<InboxItem>> &&
            itemsValue != null &&
            itemsValue.isEmpty);
    return ListView(
      padding: pagePadding,
      children: [
        const ScreenHeader('Inbox', 'Capture first, organise later.'),
        if (showTopPill)
          Row(children: [_NewNotePill(onTap: () => openNoteEditor(context))]),
        if (showTopPill) const SizedBox(height: 12),
        ...items.when(
          loading: () => [const Center(child: CircularProgressIndicator())],
          error: (e, _) => [EmptyState('Could not load your notes.\n$e')],
          data: (notes) => notes.isEmpty
              ? [_InboxEmpty(onNewNote: () => openNoteEditor(context))]
              : [
                  for (var i = 0; i < notes.length; i++)
                    _NoteCard(notes[i], key: ValueKey(notes[i].id), index: i),
                  const _TipBanner(),
                ],
        ),
      ],
    );
  }
}

/// Black pill that opens the note editor (design frame "05 Inbox").
class _NewNotePill extends StatelessWidget {
  const _NewNotePill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'New note',
      child: Material(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, size: 16, color: scheme.onPrimary),
                const SizedBox(width: 6),
                Text(
                  'New note',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: scheme.onPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Designed empty state shown instead of the plain [EmptyState] text;
/// the shared widget is kept for the error case. Mirrors _TasksEmpty.
class _InboxEmpty extends StatelessWidget {
  const _InboxEmpty({required this.onNewNote});

  final VoidCallback onNewNote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: dark ? _tintDark : _tintLight,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.inbox_outlined, size: 32, color: accent),
          ),
          const SizedBox(height: 16),
          Text(
            'Your inbox is empty.',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Capture a thought to get started.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          _NewNotePill(onTap: onNewNote),
        ],
      ),
    );
  }
}

/// Static tip row under the note list (design frame "05 Inbox"); only
/// shown when there is at least one note.
class _TipBanner extends StatelessWidget {
  const _TipBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final tintText = dark ? _tintTextDark : _tintTextLight;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome, size: 18, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Tip: sparkle turns a note into suggested tasks you can apply.',
              style: TextStyle(fontSize: 12, color: tintText),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteCard extends ConsumerWidget {
  const _NoteCard(this.note, {super.key, this.index = 0});

  final InboxItem note;

  /// Position in the visible list, used only for the entrance stagger.
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final tintText = dark ? _tintTextDark : _tintTextLight;
    final iconBg = dark ? _iconBgDark : _iconBgLight;
    final repository = ref.read(inboxRepositoryProvider);

    Widget iconButton(IconData icon, String label, VoidCallback onPressed) =>
        Tooltip(
          message: label,
          child: Material(
            color: iconBg,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: SizedBox(
                width: 32,
                height: 32,
                child: Icon(icon, size: 16, color: scheme.onSurface),
              ),
            ),
          ),
        );

    final card = Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              note.content,
              style: TextStyle(fontSize: 14, color: scheme.onSurface),
            ),
            const SizedBox(height: 8),
            Text(
              DateFormat('d MMM yyyy').format(note.createdAt),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Divider(height: 1, thickness: 1, color: scheme.outline),
            const SizedBox(height: 8),
            Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Suggest tasks',
                  child: Material(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => openInterpretSheet(context, note),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.auto_awesome, size: 14, color: accent),
                            const SizedBox(width: 5),
                            Text(
                              'Suggest tasks',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: tintText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                iconButton(
                  Icons.edit_outlined,
                  'Edit',
                  () => openNoteEditor(context, note: note),
                ),
                const SizedBox(width: 6),
                iconButton(
                  Icons.check,
                  'Mark processed',
                  () => repository.setStatus(note.id, InboxStatus.processed),
                ),
                const SizedBox(width: 6),
                iconButton(Icons.archive_outlined, 'Archive', () async {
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

    // Light stagger fade+rise on entrance, as in TaskCard.
    // Reduced motion skips it.
    if (MediaQuery.of(context).disableAnimations) return card;
    final delayMs = (index.clamp(0, 6) * 40).toInt();
    const fadeMs = 180;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: delayMs + fadeMs),
      builder: (context, value, child) {
        final local = ((value * (delayMs + fadeMs) - delayMs) / fadeMs).clamp(
          0.0,
          1.0,
        );
        final eased = Curves.easeOut.transform(local);
        return Opacity(
          opacity: eased,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - eased)),
            child: child,
          ),
        );
      },
      child: card,
    );
  }
}
