import 'package:flutter/material.dart';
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
import 'profile_screen.dart';

/// Three destinations plus the floating assistant button.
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

    final floatingIcon = RotationTransition(
      turns: Tween<double>(begin: 0.0, end: 1.0).animate(_spinController),
      child: const Icon(Icons.auto_awesome),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('TaskMasta'),
        actions: [
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.account_circle),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: IndexedStack(
            index: _index,
            children: const [TasksScreen(), InboxScreen(), CalendarScreen()],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'AI assistant',
        onPressed: () => showAssistantSheet(context),
        child: floatingIcon,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.check_box_outlined),
            label: 'Tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.inbox_outlined),
            label: 'Inbox',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            label: 'Calendar',
          ),
        ],
      ),
    );
  }
}
