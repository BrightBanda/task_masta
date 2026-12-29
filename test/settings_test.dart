import 'dart:convert';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_masta/app/app.dart';
import 'package:task_masta/core/database/app_database.dart';
import 'package:task_masta/features/notifications/data/notifications_api.dart';
import 'package:task_masta/features/notifications/data/push_service.dart';

class _FakePushService implements PushService {
  bool permissionGranted = true;
  bool started = false;
  bool stopped = false;
  bool permissionRequested = false;
  void Function(String fid)? onFid;
  String? _fid;

  @override
  bool get available => true;

  @override
  String? get fid => _fid;

  @override
  Future<bool> requestPermission() async {
    permissionRequested = true;
    return permissionGranted;
  }

  @override
  Future<void> start(void Function(String fid) onFid) async {
    started = true;
    this.onFid = onFid;
    _fid = 'fid-1';
    onFid('fid-1');
  }

  @override
  Future<void> stop() async {
    stopped = true;
    _fid = null;
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('theme can follow the system or be set to light/dark', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const TaskMastaApp(),
      ),
    );
    await _settle(tester);

    ThemeMode mode() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

    expect(mode(), ThemeMode.system);

    await tester.tap(find.byTooltip('Profile'));
    await _settle(tester);
    expect(find.text('Follows your device setting'), findsOneWidget);

    await tester.tap(find.text('Theme'));
    await _settle(tester);
    await tester.tap(find.text('Dark'));
    await _settle(tester);
    expect(mode(), ThemeMode.dark);
    expect(find.text('Dark theme'), findsOneWidget);

    await tester.tap(find.text('Theme'));
    await _settle(tester);
    await tester.tap(find.text('System default'));
    await _settle(tester);
    expect(mode(), ThemeMode.system);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  });

  testWidgets(
    'push notifications toggle registers and unregisters the device',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final push = _FakePushService();
      final requests = <String>[];
      final api = NotificationsApi(
        MockClient((request) async {
          requests.add(request.url.path);
          if (request.url.path.endsWith('/test')) {
            return http.Response(
              jsonEncode({'sent': 1, 'failed': 0, 'detail': ''}),
              200,
            );
          }
          return http.Response(jsonEncode({'registered': true}), 200);
        }),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            pushServiceProvider.overrideWithValue(push),
            notificationsApiProvider.overrideWithValue(api),
          ],
          child: const TaskMastaApp(),
        ),
      );
      await _settle(tester);
      await tester.tap(find.byTooltip('Profile'));
      await _settle(tester);

      expect(find.text('Push notifications'), findsOneWidget);
      expect(
        find.text('Off — enable to receive alerts on this device'),
        findsOneWidget,
      );
      expect(find.text('Send test notification'), findsNothing);

      await tester.tap(find.byType(Switch));
      await _settle(tester);

      expect(push.permissionRequested, isTrue);
      expect(push.started, isTrue);
      expect(requests, contains('/api/v1/notifications/register'));
      expect(find.text('Send test notification'), findsOneWidget);

      await tester.tap(find.text('Send test notification'));
      await _settle(tester);
      expect(find.text('Test notification sent to 1 device.'), findsOneWidget);

      await tester.tap(find.byType(Switch));
      await _settle(tester);
      expect(push.stopped, isTrue);
      expect(requests, contains('/api/v1/notifications/unregister'));
      expect(
        find.text('Off — enable to receive alerts on this device'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(db.close);
    },
  );

  testWidgets('a denied permission leaves push notifications off', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final push = _FakePushService()..permissionGranted = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          pushServiceProvider.overrideWithValue(push),
        ],
        child: const TaskMastaApp(),
      ),
    );
    await _settle(tester);
    await tester.tap(find.byTooltip('Profile'));
    await _settle(tester);
    await tester.tap(find.byType(Switch));
    await _settle(tester);

    expect(push.started, isFalse);
    expect(
      find.text('Off — enable to receive alerts on this device'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Notifications are blocked. Allow them in your device settings.',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  });
}
