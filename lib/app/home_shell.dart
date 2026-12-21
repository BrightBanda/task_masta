import 'package:flutter/material.dart';

import '../features/assistant/presentation/assistant_sheet.dart';
import '../features/calendar/presentation/calendar_screen.dart';
import '../features/inbox/presentation/inbox_screen.dart';
import '../features/tasks/presentation/tasks_screen.dart';
import 'profile_screen.dart';

/// Three destinations plus the floating assistant button.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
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
        child: const Icon(Icons.auto_awesome),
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
