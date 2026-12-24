import 'package:material_ui/material_ui.dart';

import 'home_shell.dart';
import 'theme.dart';

class TaskMastaApp extends StatefulWidget {
  const TaskMastaApp({super.key});

  @override
  TaskMastaAppState createState() => TaskMastaAppState();
}

/// Application state. UI-only concerns (e.g. theme mode); no backend logic.
class TaskMastaAppState extends State<TaskMastaApp> {
  ThemeMode _mode = ThemeMode.light;

  void toggleTheme() {
    setState(() {
      _mode = _mode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TaskMasta',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: _mode,
      home: const HomeShell(),
    );
  }
}
