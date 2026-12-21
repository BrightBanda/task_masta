import 'package:flutter/material.dart';

import 'home_shell.dart';
import 'theme.dart';

class TaskMastaApp extends StatelessWidget {
  const TaskMastaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TaskMasta',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: const HomeShell(),
    );
  }
}
