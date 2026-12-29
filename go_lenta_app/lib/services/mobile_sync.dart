import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../config.dart';

enum AppEvent { open, designer, view, whatsapp }

/// Personal details and artwork go only to the explicit CRM order endpoint.
/// Events never include the order form, Android identifiers or design text.
class MobileSync with WidgetsBindingObserver {
  MobileSync._();
  static final instance = MobileSync._();

  static const _api = String.fromEnvironment(
    'GO_LENTA_API',
    defaultValue: kReleaseMode ? 'https://go-lenta-admin.vercel.app' : '',
  );
  static const _timeout = Duration(seconds: 6);
  static const _limit = 500;
  final _queue = <String>[];
  final _images = <String, Future<File>>{};
  final _random = Random.secure();
  late final SharedPreferences _prefs;
  late final String _installation;
  late final Uri _base;
  bool _enabled = false;
  bool _sending = false;
  bool _updating = false;
  Timer? _timer;
  String get _cacheKey => 'store.config.$_api';
  String get _eventsKey => 'store.queue.$_api';

  String _id() => List.generate(
    16,
    (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  Future<void> start() async {
    if (kIsWeb || _api.isEmpty || _enabled) return;
    final uri = Uri.tryParse(_api);
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) return;
    final local = uri.host == '127.0.0.1' || uri.host == 'localhost';
    if (uri.scheme != 'https' && !(local && uri.scheme == 'http')) return;
    _base = uri;
    _prefs = await SharedPreferences.getInstance();
    const key = 'store.installation';
    _installation = _prefs.getString(key) ?? _id();
    if (!_prefs.containsKey(key)) await _prefs.setString(key, _installation);
    _queue.addAll(_prefs.getStringList(_eventsKey) ?? []);
    final cached = _prefs.getString(_cacheKey);
    if (cached != null) {
      try {
        _publish(cached);
      } catch (_) {
        await _prefs.remove(_cacheKey);
      }
    }
    _enabled = true;
    WidgetsBinding.instance.addObserver(this);
    track(AppEvent.open);
    _resume();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer?.cancel();
    if (state == AppLifecycleState.resumed) {
      _designTime?.start();
      _resume();
    } else {
      _designTime?.stop();
    }
  }

  void _resume() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
    _refresh();
  }

  final _fonts = <String>{};
  void _publish(String json) {
    AppState.instance.publishStore(jsonDecode(json) as Map<String, dynamic>);
    _ensureFonts();
  }

  void _ensureFonts() {
    for (final row in AppState.instance.store.studio.rows('design')) {
      final String font = row['font'] ?? '';
      if (RegExp(r'^/uploads/[a-f0-9]{64}\.ttf$').hasMatch(font) &&
          _fonts.add(font)) {
        unawaited(_loadFont(font));
      }
    }
  }

  Future<void> _loadFont(String font) async {
    try {
      final bytes = await _fetch(font);
      if (bytes == null) throw const FormatException();
      final loader = FontLoader(
        font,
      )..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(bytes))));
      await loader.load();
      AppState.instance.refreshStudio();
    } catch (_) {
      _fonts.remove(font);
    }
  }

  Future<void> _refresh() async {
    if (_updating) return;
    _updating = true;
    if (AppState.instance.store.studio.data.isNotEmpty) {
      unawaited(_report());
      AppState.instance.refreshStudio();
    }
    unawaited(_flush());
    try {
      final revision = AppState.instance.store.revision;
      final raw = await _fetch('/api/app/config', revision: revision);
      if (raw == null) {
        // A font may have failed to load while the cached catalog was offline.
        _ensureFonts();
        return;
      }
      final text = utf8.decode(raw);
      if (_prefs.getString(_cacheKey) != text) {
        _publish(text);
        await _prefs.setString(_cacheKey, text);
      }
    } catch (_) {
      // Retain the complete last good catalog, including deliberate empty lists.
    } finally {
      _updating = false;
    }
  }

  void track(
    AppEvent event, {
    String itemId = '',
    int quantity = 0,
    int amount = 0,
  }) {
    if (!_enabled) return;
    final data = {
      'id': _id(),
      'type': event.name,
      'at': DateTime.now().toUtc().toIso8601String(),
      'lang': AppState.instance.language.name,
      'version': AppConfig.buildStamp,
      'itemId': itemId,
      'quantity': quantity,
      'amount': amount,
    };
    if (_queue.length >= _limit) _queue.removeAt(0);
    _queue.add(jsonEncode(data));
    unawaited(_flush());
  }

  Future<void> _flush() async {
    if (_queue.isEmpty) return;
    try {
      await _prefs.setStringList(_eventsKey, List.of(_queue));
      if (_sending || _queue.isEmpty) return;
      _sending = true;
      try {
        while (_queue.isNotEmpty) {
          final batch = _queue.take(100).toList();
          final reply = await _fetch(
            '/api/app/events',
            body: {
              'installId': _installation,
              'events': batch.map(jsonDecode).toList(),
            },
          );
          if (reply == null || jsonDecode(utf8.decode(reply))['ok'] != true) {
            return;
          }
          _queue.removeWhere(batch.contains);
          await _prefs.setStringList(_eventsKey, List.of(_queue));
        }
      } finally {
        _sending = false;
      }
    } catch (_) {
      // The event IDs are stable on retry, so a lost acknowledgement is safe.
    }
  }

  Future<List<int>?> _fetch(
    String path, {
    Map<String, Object?>? body,
    int revision = 0,
  }) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client
          .openUrl(body == null ? 'GET' : 'POST', _base.resolve(path))
          .timeout(_timeout);
      request.followRedirects = false;
      if (revision > 0) {
        request.headers.set(HttpHeaders.ifNoneMatchHeader, '"$revision"');
      }
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(body)));
      }
      final response = await request.close().timeout(_timeout);
      if (response.statusCode == 304) return null;
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final bytes = BytesBuilder(copy: false);
      await for (final block in response.timeout(_timeout)) {
        bytes.add(block);
        if (bytes.length > 5 * 1024 * 1024) {
          throw const FormatException('Response too large');
        }
      }
      return bytes.takeBytes();
    } finally {
      client.close(force: true);
    }
  }

  String newId() => _id();
  Future<void> order(Map<String, Object?> body) async {
    if (!_enabled) throw StateError('Offline');
    final response = await _fetch('/api/app/orders', body: body);
    final result = response == null ? null : jsonDecode(utf8.decode(response));
    if (result is! Map ||
        result['id'] != body['id'] ||
        result['amount'] != body['amount']) {
      throw StateError('Order');
    }
  }

  final Map<String, Object> _details = {'screen': 'Каталог'};
  Stopwatch? _designTime;
  String _campaign = '';
  Future<void> journey(String stage) async {
    if (!_enabled || AppState.instance.store.studio.data.isEmpty) return;
    final banner = _campaign;
    if (stage == 'sent') _campaign = '';
    try {
      await _fetch(
        '/api/app/journey',
        body: {'id': _id(), 'stage': stage, 'banner': banner},
      );
    } catch (_) {}
  }

  void activity({int? tab, String? color, String? font, String? banner}) {
    if (!_enabled) return;
    if (tab != null) {
      if (tab == 1) {
        _designTime ??= Stopwatch()..start();
      } else {
        if (_designTime != null) {
          _details['seconds'] = _designTime!.elapsed.inSeconds;
        }
        _designTime = null;
      }
      _details['screen'] = [
        'Каталог',
        'Дизайн',
        'Аксессуарлар',
        'Байланыс',
      ][tab];
    }
    if (color != null) _details['color'] = color;
    if (font != null) _details['font'] = font;
    if (banner != null) {
      _campaign = banner;
      _details['banner'] = banner;
      unawaited(journey('click'));
    }
    if (color == null && font == null) unawaited(_report());
  }

  Future<void> _report() async {
    if (_designTime != null) {
      _details['seconds'] = _designTime!.elapsed.inSeconds;
    }
    try {
      await _fetch(
        '/api/app/activity',
        body: {
          'id': _installation,
          'platform': Platform.isAndroid
              ? 'android'
              : Platform.isIOS
              ? 'ios'
              : 'other',
          ..._details,
        },
      );
    } catch (_) {}
  }

  Future<File> image(String path) => _images.putIfAbsent(
    path,
    () => _loadImage(path).whenComplete(() {
      _images.remove(path);
    }),
  );

  Future<File> _loadImage(String path) async {
    if (!_enabled ||
        !RegExp(
          r'^/uploads/[a-zA-Z0-9_-]+\.(webp|png|jpe?g)$',
        ).hasMatch(path)) {
      throw const FormatException('Invalid upload path');
    }
    final cache = await getTemporaryDirectory();
    final file = File('${cache.path}/go-lenta-${path.split('/').last}');
    if (await file.exists()) return file;
    final bytes = await _fetch(path);
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('Empty image');
    }
    final temp = await File('${file.path}.part').writeAsBytes(bytes);
    return temp.rename(file.path);
  }
}
