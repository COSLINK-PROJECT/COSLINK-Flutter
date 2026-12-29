import 'dart:convert';

import '../platform/native_bridge.dart';

class Tokens {
  const Tokens(this.access, this.refresh);

  final String access;
  final String refresh;
}

/// 会话令牌持久化抽象；测试使用 [MemorySessionStore]。
abstract class SessionStore {
  Future<Tokens?> read();

  /// 返回是否成功持久化；false 时会话仅在当前进程内有效（temporary）。
  Future<bool> write(Tokens tokens);

  Future<void> clear();
}

/// 内存会话：单元测试与无原生宿主环境使用。
class MemorySessionStore implements SessionStore {
  Tokens? _saved;

  @override
  Future<Tokens?> read() async => _saved;

  @override
  Future<bool> write(Tokens tokens) async {
    _saved = tokens;
    return true;
  }

  @override
  Future<void> clear() async {
    _saved = null;
  }
}

/// 原生 Android Keystore 加密存储（AES/GCM，AAD 绑定 API origin），不含明文回退。
class SecureSessionStore implements SessionStore {
  SecureSessionStore({required this.origin, NativeBridge? bridge})
    : _bridge = bridge ?? const NativeBridge();

  final String origin;
  final NativeBridge _bridge;

  @override
  Future<Tokens?> read() async {
    try {
      final raw = await _bridge.readSession(origin);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        await clear();
        return null;
      }
      final access = (decoded['access'] ?? '').toString();
      final refresh = (decoded['refresh'] ?? '').toString();
      if (access.isEmpty || refresh.isEmpty) {
        await clear();
        return null;
      }
      return Tokens(access, refresh);
    } catch (_) {
      try {
        await clear();
      } catch (_) {}
      return null;
    }
  }

  @override
  Future<bool> write(Tokens tokens) async {
    if (tokens.access.isEmpty || tokens.refresh.isEmpty) return false;
    try {
      return await _bridge.writeSession(
        origin: origin,
        access: tokens.access,
        refresh: tokens.refresh,
      );
    } catch (_) {
      try {
        await clear();
      } catch (_) {}
      return false;
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _bridge.clearSession();
    } catch (_) {}
  }
}
