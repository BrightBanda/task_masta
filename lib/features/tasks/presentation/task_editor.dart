import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../../core/widgets/common.dart';
import '../application/task_providers.dart';
import '../domain/task_draft.dart';
import '../domain/task_enums.dart';

/// Creates a task, or edits [task] when one is given.
Future<void> openTaskEditor(
  BuildContext context, {
  Task? task,
  String? initialDueDate,
}) => showFormSheet(
  context,
  _TaskEditor(task: task, initialDueDate: initialDueDate),
);

Future<void> deleteTask(BuildContext context, WidgetRef ref, Task task) async {
  final repository = ref.read(taskRepositoryProvider);
  if (await confirm(context, 'Delete "${task.title}"?', 'Delete')) {
    await repository.delete(task.id);
  }
}

class _TaskEditor extends ConsumerStatefulWidget {
  const _TaskEditor({this.task, this.initialDueDate});

  final Task? task;
  final String? initialDueDate;

  @override
  ConsumerState<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends ConsumerState<_TaskEditor> {
  late final _title = TextEditingController(text: widget.task?.title);
  late final _description = TextEditingController(
    text: widget.task?.description,
  );
  late final _category = TextEditingController(text: widget.task?.category);
  late var _priority = widget.task?.priority ?? TaskPriority.normal;
  late String? _dueDate = widget.task?.dueDate ?? widget.initialDueDate;
  late DateTime? _scheduledAt = widget.task?.scheduledAt;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDate(DateTime? initial) => showDatePicker(
    context: context,
    initialDate: initial ?? DateTime.now(),
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );

  Future<void> _pickDue() async {
    final date = await _pickDate(
      _dueDate == null ? null : parseDateKey(_dueDate!),
    );
    if (date != null) setState(() => _dueDate = dateKey(date));
  }

  Future<void> _pickScheduled() async {
    final date = await _pickDate(_scheduledAt);
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt ?? DateTime.now()),
    );
    if (time == null) return;
    setState(
      () => _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  Future<void> _save() async {
    String? clean(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final draft = TaskDraft(
      title: _title.text,
      description: clean(_description),
      priority: _priority,
      category: clean(_category),
      dueDate: _dueDate,
      scheduledAt: _scheduledAt,
    );
    final invalid = draft.validate();
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    setState(() => _saving = true);
    try {
      final repository = ref.read(taskRepositoryProvider);
      widget.task == null
          ? await repository.create(draft)
          : await repository.update(widget.task!.id, draft);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save: $e';
        });
      }
    }
  }

  Widget _dateField(
    String label,
    String? value,
    VoidCallback onPick,
    VoidCallback onClear,
  ) => InkWell(
    onTap: onPick,
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: value == null
            ? const Icon(Icons.event_outlined)
            : IconButton(
                tooltip: 'Clear $label',
                icon: const Icon(Icons.close),
                onPressed: onClear,
              ),
      ),
      child: Text(value ?? 'Not set'),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.task == null ? 'New task' : 'Edit task',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          gap,
          TextField(
            controller: _title,
            autofocus: widget.task == null,
            maxLength: 200,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Title',
              counterText: '',
            ),
          ),
          gap,
          TextField(
            controller: _description,
            minLines: 2,
            maxLines: 4,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Description',
              counterText: '',
            ),
          ),
          gap,
          DropdownButtonFormField<TaskPriority>(
            initialValue: _priority,
            decoration: const InputDecoration(labelText: 'Priority'),
            items: [
              for (final p in TaskPriority.values)
                DropdownMenuItem(value: p, child: Text(p.name)),
            ],
            onChanged: (p) => _priority = p ?? _priority,
          ),
          gap,
          TextField(
            controller: _category,
            decoration: const InputDecoration(labelText: 'Category'),
          ),
          gap,
          _dateField(
            'Due date',
            _dueDate,
            _pickDue,
            () => setState(() => _dueDate = null),
          ),
          gap,
          _dateField(
            'Scheduled time',
            _scheduledAt == null
                ? null
                : DateFormat('d MMM yyyy, HH:mm').format(_scheduledAt!),
            _pickScheduled,
            () => setState(() => _scheduledAt = null),
          ),
          if (_error != null) ...[
            gap,
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          gap,
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save task'),
          ),
        ],
      ),
    );
  }
}
