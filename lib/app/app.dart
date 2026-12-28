import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'home_shell.dart';
import 'theme.dart';
import 'theme_controller.dart';

/// Root widget. Theme mode comes from [themeModeProvider] (system by default).
class TaskMastaApp extends ConsumerWidget {
  const TaskMastaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'TaskMasta',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      home: const HomeShell(),
    );
  }
}
