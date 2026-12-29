import 'dart:async';
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_state.dart';

class StorePush {
  static const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _key = String.fromEnvironment('FIREBASE_API_KEY');
  static const _app = String.fromEnvironment('FIREBASE_APP_ID');
  static const _sender = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const configured =
      !kIsWeb && project != '' && _key != '' && _app != '' && _sender != '';
  static final enabled = ValueNotifier(false);
  static final item = ValueNotifier('');
  static String language = '';
  static Future<void> start() async {
    if (!configured) return;
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: _key,
          appId: _app,
          messagingSenderId: _sender,
          projectId: project,
        ),
      );
      final messaging = FirebaseMessaging.instance;
      void open(RemoteMessage m) {
        final target = m.data['item'];
        if (target is String) item.value = target;
      }

      FirebaseMessaging.onMessageOpenedApp.listen(open);
      final initial = await messaging.getInitialMessage();
      if (initial != null) open(initial);
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool('push.enabled') ?? false;
      // Retry pending unsubscriptions if the device was offline when disabled.
      if (enabled.value ||
          (prefs.getStringList('push.topics') ?? []).isNotEmpty) {
        await sync();
      }
      AppState.instance.addListener(() {
        if (enabled.value && language != AppState.instance.language.name) {
          unawaited(sync());
        }
      });
    } catch (_) {
      debugPrint('Push unavailable');
    }
  }

  static Future<void> toggle(bool value) async {
    if (value) {
      final permission = await FirebaseMessaging.instance.requestPermission();
      if (permission.authorizationStatus != AuthorizationStatus.authorized) {
        return;
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('push.enabled', value);
    enabled.value = value;
    await sync();
  }

  static Future<void> _pending = Future.value();
  static Future<void> sync() => _pending = _pending.then((_) => _sync());

  static Future<void> _sync() async {
    if (!configured || Firebase.apps.isEmpty) return;
    try {
      language = AppState.instance.language.name;
      final prefs = await SharedPreferences.getInstance();
      final city = (prefs.getString('order.city') ?? '').trim().toLowerCase();
      final topic = 'go-$language';
      final next = {
        if (enabled.value) topic,
        if (enabled.value && city.isNotEmpty)
          '$topic-${base64Url.encode(utf8.encode(city)).replaceAll('=', '')}',
      };
      final old = (prefs.getStringList('push.topics') ?? []).toSet();
      final messaging = FirebaseMessaging.instance;
      for (final t in old.difference(next)) {
        await messaging.unsubscribeFromTopic(t);
        old.remove(t);
        await prefs.setStringList('push.topics', old.toList());
      }
      for (final t in next) {
        await messaging.subscribeToTopic(t);
        if (old.add(t)) await prefs.setStringList('push.topics', old.toList());
      }
    } catch (_) {
      debugPrint('Push subscription pending');
    }
  }
}
