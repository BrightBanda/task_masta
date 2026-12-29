import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/widgets/common.dart';
import '../application/inbox_providers.dart';

/// Burnt-orange accent / tint from the design (light / derived dark),
/// matching tasks_screen.dart / task_card.dart.
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);
const _tintTextLight = Color(0xFF7C3E0E);
const _tintTextDark = Color(0xFFE8B07D);
const _fieldBgLight = Color(0xFFF2EFE9);
const _fieldBgDark = Color(0xFF3E3832);

Future<void> openNoteEditor(BuildContext context, {InboxItem? note}) =>
    showFormSheet(context, _NoteEditor(note));

class _NoteEditor extends ConsumerStatefulWidget {
  const _NoteEditor(this.note);

  final InboxItem? note;

  @override
  ConsumerState<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends ConsumerState<_NoteEditor> {
  late final _content = TextEditingController(text: widget.note?.content);

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_content.text.trim().isEmpty) return;
    final repository = ref.read(inboxRepositoryProvider);
    final navigator = Navigator.of(context);
    final note = widget.note;
    note == null
        ? await repository.add(_content.text)
        : await repository.edit(note.id, _content.text);
    navigator.pop();
  }

  Future<void> _delete() async {
    final repository = ref.read(inboxRepositoryProvider);
    final navigator = Navigator.of(context);
    if (await confirm(context, 'Delete this note?', 'Delete')) {
      await repository.delete(widget.note!.id);
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final tintText = dark ? _tintTextDark : _tintTextLight;
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: scheme.outline),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.note == null ? 'New note' : 'Edit note',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _content,
            autofocus: true,
            minLines: 4,
            maxLines: 10,
            maxLength: 4000,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Type a thought or brain dump…',
              filled: true,
              fillColor: dark ? _fieldBgDark : _fieldBgLight,
              contentPadding: const EdgeInsets.all(12),
              border: fieldBorder,
              enabledBorder: fieldBorder,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _save,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check, size: 16, color: scheme.onPrimary),
                const SizedBox(width: 6),
                const Text('Save note'),
              ],
            ),
          ),
          if (widget.note != null) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: _delete,
              style: TextButton.styleFrom(foregroundColor: scheme.error),
              child: const Text('Delete note'),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.secondaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(Icons.auto_awesome, size: 17, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'After saving, use Suggest tasks on the note to turn '
                    'it into tasks.',
                    style: TextStyle(fontSize: 12, color: tintText),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
