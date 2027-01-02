import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:task_masta/app/app.dart';
import 'package:task_masta/core/database/app_database.dart';
import 'package:task_masta/features/assistant/presentation/voice_wave.dart';

void main() {
  testWidgets('voice shows a wave, fills the box, and works after reopening', (
    tester,
  ) async {
    const channel = MethodChannel('plugin.csdcorp.com/speech_to_text');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => true);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Future<void> fromPlugin(String method, Object argument) =>
        messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall(method, argument)),
          (_) {},
        );

    final db = AppDatabase(NativeDatabase.memory());
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const TaskMastaApp(),
      ),
    );
    await settle();

    // Twice: the plugin keeps its first callbacks across sheets.
    for (var round = 0; round < 2; round++) {
      await tester.tap(find.byTooltip('AI assistant'));
      await settle();
      await tester.enterText(find.byType(TextField), 'Please');
      await tester.tap(find.byTooltip('Speak'));
      await tester.pump(const Duration(milliseconds: 50));
      await fromPlugin('notifyStatus', 'listening');
      await fromPlugin('soundLevelChange', 10.0);
      await tester.pump(const Duration(milliseconds: 50));
      final wave = tester.widget<VoiceWave>(find.byType(VoiceWave));
      expect(wave.level.value, 1);

      await fromPlugin(
        'textRecognition',
        jsonEncode({
          'alternates': [
            {'recognizedWords': 'buy milk', 'confidence': 0.9},
          ],
          'resultType': 2,
        }),
      );
      await fromPlugin('notifyStatus', 'notListening');
      await fromPlugin('notifyStatus', 'done');
      await settle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Please buy milk',
      );
      expect(find.byType(VoiceWave), findsNothing);
      expect(tester.takeException(), isNull);

      Navigator.of(tester.element(find.byType(TextField))).pop();
      await settle();
    }

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    await tester.runAsync(db.close);
  });
}
