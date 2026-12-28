import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/profile_screen.dart';
import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../../core/widgets/common.dart';
import '../application/task_providers.dart';
import '../domain/task_filters.dart';
import 'task_card.dart';
import 'task_editor.dart';

/// Burnt-orange accent / tint from the design (light / derived dark).
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);
const _tintLight = Color(0xFFFBEEDD);
const _tintDark = Color(0xFF3A2F24);

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key, this.onOpenCalendar});

  /// Switches the shell to the Calendar tab. Supplied by HomeShell;
  /// when null the header calendar button is disabled.
  final VoidCallback? onOpenCalendar;

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  var _tab = TaskTab.today;

  void _openNewTask() => openTaskEditor(
    context,
    // From Upcoming, start with tomorrow so the task shows up there.
    initialDueDate: _tab == TaskTab.upcoming
        ? dateKey(addDays(DateTime.now(), 1))
        : null,
  );

  String _sectionTitle(TaskTab tab) => switch (tab) {
    TaskTab.today => "Today's tasks",
    TaskTab.upcoming => 'Upcoming tasks',
    TaskTab.all => 'All tasks',
    TaskTab.completed => 'Completed',
  };

  String _emptyMessage(TaskTab tab) => switch (tab) {
    TaskTab.today => 'No tasks due today.',
    TaskTab.upcoming => 'No upcoming tasks.',
    TaskTab.all => 'You have no tasks yet.',
    TaskTab.completed => 'Completed tasks will appear here.',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;

    final now = DateTime.now();
    final tasks = ref.watch(tasksProvider);
    final loaded = tasks.value;
    // "All tasks 12": how many are in each section.
    String label(TaskTab tab) => loaded == null
        ? tab.label
        : '${tab.label}  ${filterTasks(loaded, tab, now).length}';

    final visible = loaded == null ? null : filterTasks(loaded, _tab, now);
    // Hide the section-header pill when the current tab is empty (the
    // inline empty state keeps its own button); show it while
    // loading/error or when tasks exist, matching the Inbox precedent.
    final showHeaderNewTask =
        !(tasks is AsyncData<List<Task>> &&
            loaded != null &&
            visible != null &&
            visible.isEmpty);
    final total = visible?.length ?? 0;
    final done = visible?.where((t) => t.isDone).length ?? 0;
    final todayKey = dateKey(now);
    final overdue =
        visible
            ?.where(
              (t) =>
                  !t.isDone &&
                  t.primaryDay != null &&
                  t.primaryDay!.compareTo(todayKey) < 0,
            )
            .length ??
        0;

    final List<Widget> content;
    if (tasks.isLoading && loaded == null) {
      content = [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    } else if (tasks.hasError && loaded == null) {
      content = [EmptyState('Could not load your tasks.\n${tasks.error}')];
    } else if (visible == null || visible.isEmpty) {
      content = [
        _TasksEmpty(message: _emptyMessage(_tab), onNewTask: _openNewTask),
      ];
    } else {
      content = [
        for (var i = 0; i < visible.length; i++)
          TaskCard(visible[i], key: ValueKey(visible[i].id), index: i),
      ];
    }

    return ListView(
      padding: pagePadding,
      children: [
        ScreenHeader(
          'Tasks',
          DateFormat('EEEE, d MMMM').format(now),
          // Profile replaces the old shell AppBar button (this header
          // has no AppBar any more); calendar stays next to it.
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _ProfileButton(),
              const SizedBox(width: 8),
              _CalendarButton(onTap: widget.onOpenCalendar),
            ],
          ),
        ),
        _InsightCard(
          done: done,
          total: total,
          overdue: overdue,
          accent: accent,
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final tab in TaskTab.values)
                Padding(
                  padding: EdgeInsets.only(
                    right: tab == TaskTab.values.last ? 0 : 6,
                  ),
                  child: _TabPill(
                    label: label(tab),
                    selected: tab == _tab,
                    onTap: () => setState(() => _tab = tab),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                _sectionTitle(_tab),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
            if (showHeaderNewTask) _NewTaskPill(onTap: _openNewTask),
          ],
        ),
        const SizedBox(height: 12),
        ...content,
      ],
    );
  }
}

/// Circular profile button; sole route to ProfileScreen now that the
/// shell has no AppBar (previously the AppBar profile action).
class _ProfileButton extends StatelessWidget {
  const _ProfileButton();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'Profile',
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: CircleBorder(side: BorderSide(color: scheme.outline, width: 1)),
        child: InkWell(
          customBorder: CircleBorder(
            side: BorderSide(color: scheme.outline, width: 1),
          ),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ProfileScreen()),
          ),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              Icons.account_circle,
              size: 19,
              color: scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarButton extends StatelessWidget {
  const _CalendarButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'Open calendar',
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: CircleBorder(side: BorderSide(color: scheme.outline, width: 1)),
        child: InkWell(
          customBorder: CircleBorder(
            side: BorderSide(color: scheme.outline, width: 1),
          ),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              // Nearest Material substitute for the design's Lucide
              // calendar glyph (no Lucide set / flutter_svg available).
              Icons.calendar_month_outlined,
              size: 19,
              color: onTap == null
                  ? scheme.onSurfaceVariant.withValues(alpha: 0.5)
                  : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

/// Progress summary computed from the current tab's filtered list.
class _InsightCard extends StatelessWidget {
  const _InsightCard({
    required this.done,
    required this.total,
    required this.overdue,
    required this.accent,
  });

  final int done;
  final int total;
  final int overdue;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final track = dark ? _tintDark : _tintLight;
    final fraction = total == 0 ? 0.0 : done / total;
    final percent = (fraction * 100).round();
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Today's progress",
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      total == 0 ? 'No tasks' : '$done of $total done',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '$percent%',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: fraction),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 600),
            curve: Curves.easeOut,
            builder: (context, value, _) => Container(
              height: 8,
              decoration: BoxDecoration(
                color: track,
                borderRadius: BorderRadius.circular(999),
              ),
              child: FractionallySizedBox(
                widthFactor: value.clamp(0.0, 1.0),
                alignment: Alignment.centerLeft,
                child: Container(
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
          if (overdue > 0) ...[
            const SizedBox(height: 10),
            Text(
              overdue == 1 ? '1 overdue' : '$overdue overdue',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: scheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? scheme.primary : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NewTaskPill extends StatelessWidget {
  const _NewTaskPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'New task',
      child: Material(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, size: 16, color: scheme.onPrimary),
                const SizedBox(width: 4),
                Text(
                  'New task',
                  style: TextStyle(
                    fontSize: 13,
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

class _TasksEmpty extends StatelessWidget {
  const _TasksEmpty({required this.message, required this.onNewTask});

  final String message;
  final VoidCallback onNewTask;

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
            child: Icon(Icons.fact_check_outlined, size: 30, color: accent),
          ),
          const SizedBox(height: 16),
          Text(
            'No tasks here.',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          _NewTaskPill(onTap: onNewTask),
        ],
      ),
    );
  }
}
