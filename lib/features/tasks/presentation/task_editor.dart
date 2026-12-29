import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../../core/widgets/common.dart';
import '../application/task_providers.dart';
import '../domain/task_draft.dart';
import '../domain/task_enums.dart';

/// Creates a task, or edits [task] when one is given.
///
/// A new task is due today unless a date or time is passed in, so that typing a
/// title and pressing done is enough.
Future<void> openTaskEditor(
  BuildContext context, {
  Task? task,
  String? initialDueDate,
  DateTime? initialScheduledAt,
}) => showFormSheet(
  context,
  _TaskEditor(
    task: task,
    initialDueDate: initialDueDate,
    initialScheduledAt: initialScheduledAt,
  ),
);

Future<void> deleteTask(BuildContext context, WidgetRef ref, Task task) async {
  final repository = ref.read(taskRepositoryProvider);
  if (await confirm(context, 'Delete "${task.title}"?', 'Delete')) {
    await repository.delete(task.id);
  }
}

class _TaskEditor extends ConsumerStatefulWidget {
  const _TaskEditor({this.task, this.initialDueDate, this.initialScheduledAt});

  final Task? task;
  final String? initialDueDate;
  final DateTime? initialScheduledAt;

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
  late String? _dueDate = widget.task != null
      ? widget.task!.dueDate
      : widget.initialDueDate ??
            dateKey(widget.initialScheduledAt ?? DateTime.now());
  late DateTime? _scheduledAt =
      widget.task?.scheduledAt ?? widget.initialScheduledAt;
  late var _more = _scheduledAt != null || widget.task?.category != null;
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
    final date = await _pickDate(
      _scheduledAt ?? (_dueDate == null ? null : parseDateKey(_dueDate!)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: _scheduledAt == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay.fromDateTime(_scheduledAt!),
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
    if (_saving) return;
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

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    onSelected: (_) => setState(onTap),
  );

  /// One-tap due dates, with a picker for anything else.
  Widget _dueChips() {
    final now = DateTime.now();
    final options = {
      'Today': dateKey(now),
      'Tomorrow': dateKey(addDays(now, 1)),
      'Next week': dateKey(addDays(startOfWeek(now), 7)),
    };
    final custom = _dueDate != null && !options.containsValue(_dueDate);
    return Wrap(
      spacing: 8,
      children: [
        for (final MapEntry(key: label, value: day) in options.entries)
          _chip(label, _dueDate == day, () => _dueDate = day),
        ChoiceChip(
          avatar: const Icon(Icons.event_outlined, size: 16),
          label: Text(
            custom
                ? DateFormat('EEE, d MMM').format(parseDateKey(_dueDate!))
                : 'Pick',
          ),
          selected: custom,
          showCheckmark: false,
          onSelected: (_) => _pickDue(),
        ),
        _chip('No date', _dueDate == null, () => _dueDate = null),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const gap = SizedBox(height: 10);
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Text(text, style: theme.textTheme.labelMedium),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _title,
            autofocus: widget.task == null,
            maxLength: 200,
            style: theme.textTheme.titleLarge,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              hintText: widget.task == null ? 'What needs doing?' : 'Title',
              border: InputBorder.none,
              counterText: '',
            ),
          ),
          TextField(
            controller: _description,
            minLines: 1,
            maxLines: 4,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Description (optional)',
              border: InputBorder.none,
              counterText: '',
            ),
          ),
          label('Due'),
          _dueChips(),
          label('Priority'),
          Wrap(
            spacing: 8,
            children: [
              for (final p in TaskPriority.values)
                _chip(
                  '${p.name[0].toUpperCase()}${p.name.substring(1)}',
                  _priority == p,
                  () => _priority = p,
                ),
            ],
          ),
          if (_more) ...[
            gap,
            TextField(
              controller: _category,
              decoration: const InputDecoration(labelText: 'Category'),
            ),
            gap,
            InkWell(
              onTap: _pickScheduled,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Scheduled time',
                  suffixIcon: _scheduledAt == null
                      ? const Icon(Icons.schedule)
                      : IconButton(
                          tooltip: 'Clear scheduled time',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _scheduledAt = null),
                        ),
                ),
                child: Text(
                  _scheduledAt == null
                      ? 'Not set'
                      : DateFormat('EEE, d MMM, HH:mm').format(_scheduledAt!),
                ),
              ),
            ),
          ],
          if (_error != null) ...[
            gap,
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          gap,
          Row(
            children: [
              if (!_more)
                TextButton.icon(
                  onPressed: () => setState(() => _more = true),
                  icon: const Icon(Icons.tune, size: 18),
                  label: const Text('More'),
                ),
              const Spacer(),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Save'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
