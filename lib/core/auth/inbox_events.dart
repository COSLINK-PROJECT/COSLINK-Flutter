import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

/// A socket is shared by all inbox consumers in one login session. Frames are
/// invalidations only: authorization and data always come from the REST API.
class InboxEvents with WidgetsBindingObserver {
  InboxEvents(this._open);
  final Future<WebSocket> Function() _open;
  late final _events = StreamController<String>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );
  Stream<String> get stream => _events.stream;
  WebSocket? _socket;
  bool get connected => _socket != null;
  Timer? _retry, _compensation;
  int _generation = 0, _delay = 1;

  static Uri endpoint(
    Uri api, {
    String override = const String.fromEnvironment('COSLINK_WS_URL'),
  }) {
    final secure = api.scheme == 'https';
    final uri = override.isEmpty
        ? Uri(
            scheme: secure ? 'wss' : 'ws',
            host: api.host,
            port: !secure && api.hasPort ? 8081 : null,
            path: '/ws',
          )
        : Uri.parse(override);
    if (uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.scheme != 'wss' && (secure || uri.scheme != 'ws'))) {
      throw const FormatException('无效的推送地址');
    }
    return uri;
  }

  void _start() {
    WidgetsBinding.instance.addObserver(this);
    didChangeAppLifecycleState(
      WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed,
    );
  }

  void _disconnect() {
    _generation++;
    _retry?.cancel();
    _compensation?.cancel();
    _socket?.close();
    _socket = null;
  }

  void _stop() {
    WidgetsBinding.instance.removeObserver(this);
    _disconnect();
  }

  void dispose() {
    _disconnect();
    _events.close();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _disconnect();
    if (state != AppLifecycleState.resumed || _events.isClosed) return;
    _delay = 1;
    _compensation = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!connected) _events.add('sync');
    });
    _connect(_generation);
  }

  Future<void> _connect(int generation) async {
    try {
      final socket = await _open();
      if (generation != _generation) {
        await socket.close();
        return;
      }
      _socket = socket;
      socket.pingInterval = const Duration(seconds: 20);
      _events.add('sync');
      await for (final frame in socket) {
        if (generation != _generation) break;
        if (frame is! String || frame.length > 65536) continue;
        final data = jsonDecode(frame);
        if (data is Map && data['event'] is String) {
          _delay = 1;
          _events.add(data['event'] as String);
        }
      }
    } catch (_) {
      // No token or payload logging. REST stays available on network failure.
    } finally {
      if (generation == _generation) {
        _socket?.close();
        _socket = null;
        _retry = Timer(Duration(seconds: _delay), () => _connect(generation));
        _delay = (_delay * 2).clamp(1, 30);
      }
    }
  }
}
