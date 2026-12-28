import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/assistant/application/assistant_controller.dart';
import '../features/assistant/presentation/assistant_sheet.dart';
import '../features/calendar/presentation/calendar_screen.dart';
import '../features/inbox/presentation/inbox_screen.dart';
import '../features/notifications/application/notifications_controller.dart';
import '../features/sync/application/sync_providers.dart';
import '../features/tasks/application/widget_sync.dart';
import '../features/tasks/presentation/task_editor.dart';
import '../features/tasks/presentation/tasks_screen.dart';

/// Burnt-orange accent for the active-tab dot (matches tasks_screen.dart).
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);

/// Three destinations plus the floating assistant button.
///
/// There is no AppBar: each screen shows its own header. Destinations
/// are a floating pill at bottom-left with the assistant button beside
/// it, drawn over the content (see [_NavPill] / [_AssistantButton]).
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with SingleTickerProviderStateMixin {
  /// Talks to MainActivity, which knows if the widget's + button was tapped.
  static const _widgetChannel = MethodChannel('task_masta/widget');

  int _index = 0;
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
    // A widget button tapped while the app is open.
    _widgetChannel.setMethodCallHandler((call) async {
      if (!mounted) return;
      switch (call.method) {
        case 'widgetAddTask':
          openTaskEditor(context);
        case 'widgetOpenAssistant':
          showAssistantSheet(context);
      }
    });
    // A widget button tapped while the app was closed.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _openIfLaunchedByWidget(),
    );
  }

  Future<void> _openIfLaunchedByWidget() async {
    try {
      final launchAdd = await _widgetChannel.invokeMethod<bool>(
        'consumeAddTask',
      );
      if (launchAdd == true && mounted) openTaskEditor(context);
      final launchAssistant = await _widgetChannel.invokeMethod<bool>(
        'consumeOpenAssistant',
      );
      if (launchAssistant == true && mounted) showAssistantSheet(context);
    } on MissingPluginException {
      // Not running on Android.
    }
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final assistant = ref.watch(assistantControllerProvider);
    ref.watch(widgetSyncProvider);
    ref.watch(syncSchedulerProvider);
    // Starts FCM registration on launch when notifications are enabled.
    ref.watch(notificationsControllerProvider);

    // Spin the floating button while a background job is running.
    if (assistant.backgroundBusy && !_spinController.isAnimating) {
      _spinController.repeat();
    } else if (!assistant.backgroundBusy && _spinController.isAnimating) {
      _spinController.stop();
    }

    final scheme = Theme.of(context).colorScheme;
    final floatingIcon = RotationTransition(
      turns: Tween<double>(begin: 0.0, end: 1.0).animate(_spinController),
      child: Icon(Icons.auto_awesome, size: 28, color: scheme.onPrimary),
    );

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Stack(
            children: [
              // Content clears the status bar; the bottom inset is left
              // to the floating cluster / pagePadding instead.
              SafeArea(
                top: true,
                bottom: false,
                child: IndexedStack(
                  index: _index,
                  children: [
                    // Header calendar button on Tasks jumps to the Calendar tab (2).
                    TasksScreen(
                      onOpenCalendar: () {
                        if (mounted) setState(() => _index = 2);
                      },
                    ),
                    const InboxScreen(),
                    const CalendarScreen(),
                  ],
                ),
              ),
              // Floating bottom cluster: pill + assistant button, inside
              // the width-capped content so margins align with content
              // on wide screens. The Expanded pill takes whatever width
              // remains after both 20px margins, the 12px gap and the
              // 64px button (274px at a 390px content width).
              Positioned(
                left: 20,
                right: 20,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  left: false,
                  right: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: _NavPill(
                            selectedIndex: _index,
                            onSelect: (i) => setState(() => _index = i),
                          ),
                        ),
                        const SizedBox(width: 12),
                        _AssistantButton(
                          icon: floatingIcon,
                          onTap: () => showAssistantSheet(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating destination pill: 60px tall, fully rounded, three equal
/// icon-only slots with a burnt-orange dot under the active icon.
///
/// Icons are the nearest Material substitutes for the design's Lucide
/// glyphs (list-checks / inbox / calendar): no Lucide set ships with
/// material_ui and flutter_svg is not a dependency, so swap these for
/// lucide_icons if that dependency is ever approved.
class _NavPill extends StatelessWidget {
  const _NavPill({required this.selectedIndex, required this.onSelect});

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = theme.brightness == Brightness.dark
        ? _accentDark
        : _accentLight;

    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border.all(color: scheme.outline, width: 1),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _NavSlot(
              icon: Icons.checklist_outlined,
              label: 'Tasks',
              selected: selectedIndex == 0,
              accent: accent,
              onTap: () => onSelect(0),
            ),
          ),
          Expanded(
            child: _NavSlot(
              icon: Icons.inbox_outlined,
              label: 'Inbox',
              selected: selectedIndex == 1,
              accent: accent,
              onTap: () => onSelect(1),
            ),
          ),
          Expanded(
            child: _NavSlot(
              icon: Icons.calendar_month_outlined,
              label: 'Calendar',
              selected: selectedIndex == 2,
              accent: accent,
              onTap: () => onSelect(2),
            ),
          ),
        ],
      ),
    );
  }
}

/// One icon-only destination slot. The dot slot is always reserved so
/// switching tabs never changes the pill height.
class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 23,
                color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 2),
              SizedBox(
                width: 5,
                height: 5,
                child: selected
                    ? Container(
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 64px circular assistant button, vertically centred on the 60px pill
/// (2px protrusion top and bottom) via the cluster Row's centre alignment.
class _AssistantButton extends StatelessWidget {
  const _AssistantButton({required this.icon, required this.onTap});

  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'AI assistant',
      child: Material(
        color: scheme.primary,
        shape: const CircleBorder(),
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 64, height: 64, child: Center(child: icon)),
        ),
      ),
    );
  }
}
