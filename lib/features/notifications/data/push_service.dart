import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const notificationChannelId = 'taskmasta_notifications';
const notificationChannelName = 'TaskMasta notifications';
const notificationChannelDescription = 'Reminders and updates from TaskMasta';

/// Runs in a background isolate for data messages. Notification payloads are
/// displayed by the system automatically; this keeps Firebase initialized.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

/// Device side of push notifications, behind an interface so tests can fake it.
abstract class PushService {
  bool get available;
  String? get fid;

  Future<bool> requestPermission();
  Future<void> start(void Function(String fid) onFid);
  Future<void> stop();
}

/// Firebase Cloud Messaging + local notifications for foreground messages.
class FcmPushService implements PushService {
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  StreamSubscription<String>? _registeredSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedSub;
  bool _localReady = false;
  bool _started = false;
  String? _fid;

  @override
  String? get fid => _fid;

  @override
  bool get available => Firebase.apps.isNotEmpty;

  Future<void> _ensureLocalReady() async {
    if (_localReady) return;
    _localReady = true;
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
    );
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        notificationChannelId,
        notificationChannelName,
        description: notificationChannelDescription,
        importance: Importance.high,
      ),
    );
  }

  @override
  Future<bool> requestPermission() async {
    if (!available) return false;
    await _ensureLocalReady();
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? true;
    }
    final settings = await FirebaseMessaging.instance.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<void> start(void Function(String fid) onFid) async {
    if (!available || _started) return;
    await _ensureLocalReady();
    _started = true;
    final messaging = FirebaseMessaging.instance;

    // The FID is delivered asynchronously, so listen before calling register().
    _registeredSub = messaging.onRegistered.listen(
      (fid) {
        _fid = fid;
        onFid(fid);
      },
      onError: (Object error) {
        debugPrint('FCM registration failed: $error');
      },
    );
    _onMessageSub = FirebaseMessaging.onMessage.listen(_showForeground);
    _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((_) {});
    await messaging.register();
  }

  @override
  Future<void> stop() async {
    if (!available || !_started) return;
    final messaging = FirebaseMessaging.instance;
    await _registeredSub?.cancel();
    await _onMessageSub?.cancel();
    await _onOpenedSub?.cancel();
    _registeredSub = null;
    _onMessageSub = null;
    _onOpenedSub = null;
    _started = false;
    _fid = null;
    try {
      await messaging.unregister();
    } catch (error) {
      debugPrint('FCM unregister failed: $error');
    }
  }

  /// FCM does not show system notifications while the app is in the foreground,
  /// so mirror them through flutter_local_notifications.
  Future<void> _showForeground(RemoteMessage message) async {
    final notification = message.notification;
    final title =
        notification?.title ?? message.data['title'] as String? ?? 'TaskMasta';
    final body = notification?.body ?? message.data['body'] as String? ?? '';
    try {
      await _local.show(
        id: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            notificationChannelId,
            notificationChannelName,
            channelDescription: notificationChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_notification',
          ),
        ),
      );
    } catch (error) {
      debugPrint('Could not show notification: $error');
    }
  }
}

final pushServiceProvider = Provider<PushService>((ref) => FcmPushService());
