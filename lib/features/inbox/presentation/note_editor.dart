import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/widgets/common.dart';
import '../application/inbox_providers.dart';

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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.note == null ? 'New note' : 'Edit note',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _content,
            autofocus: true,
            minLines: 4,
            maxLines: 10,
            maxLength: 4000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Type a thought or brain dump…',
            ),
          ),
          FilledButton(onPressed: _save, child: const Text('Save')),
          if (widget.note != null)
            TextButton(
              onPressed: _delete,
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: const Text('Delete note'),
            ),
        ],
      ),
    );
  }
}
