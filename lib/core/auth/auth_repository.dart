import 'dart:io';

import 'inbox_events.dart';
import '../api/api_client.dart';
import '../models/user.dart';
import '../utils/json_utils.dart';
import 'device_headers.dart';
import 'session_store.dart';

class _Session {
  _Session(this.tokens, this.persistent);

  Tokens tokens;
  bool persistent;
}

/// 令牌和账号请求的仓库：401 时单飞刷新一次并重放原请求；
/// 公开读接口在令牌失效时降级匿名；上传请求的 multipart 表单在重放时复用同一份字节。
class AuthRepository {
  AuthRepository({ApiTransport? transport, SessionStore? store})
    : transport = transport ?? HttpApi(),
      _store = store ?? MemorySessionStore();

  final ApiTransport transport;
  final SessionStore _store;

  InboxEvents? _inbox;
  InboxEvents? get inbox {
    final api = transport;
    final session = _session;
    if (api is! HttpApi || session == null) return null;
    return _inbox ??= InboxEvents(() async {
      final url = InboxEvents.endpoint(Uri.parse(api.baseUrl));
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 6);
      try {
        return await WebSocket.connect(
          url.toString(),
          customClient: client,
          headers: {
            HttpHeaders.authorizationHeader: 'Bearer ${session.tokens.access}',
          },
        ).timeout(const Duration(seconds: 10));
      } finally {
        client.close(force: true);
      }
    });
  }

  _Session? _session;
  void _replaceSession(_Session? next) {
    _inbox?.dispose();
    _inbox = null;
    _session = next;
  }

  Future<Tokens>? _refreshFlight;

  bool get signedIn => _session != null;
  bool get temporary => _session != null && !_session!.persistent;

  Future<User?> restore() async {
    final saved = await _store.read();
    if (saved == null) return null;
    _replaceSession(_Session(saved, true));
    return me();
  }

  /// 发送六位验证码：含 `@` 走邮箱，否则按手机号走短信；10 分钟有效。
  Future<bool> sendCode(String target) async {
    final phone = !target.contains('@');
    final data = await _public(
      'POST',
      phone ? 'auth/sms/send' : 'auth/email/send',
      body: phone ? {'phone': target.trim()} : {'email': target.trim()},
    );
    return (data['delivery'] ?? '').toString() == 'file';
  }

  /// 密码登录：identifier 为邮箱或 11 位手机号，服务端按类型校验。
  Future<User> login(String identifier, String password) async {
    final target = identifier.trim();
    final data = await _public(
      'POST',
      'auth/login',
      body: target.contains('@')
          ? {'email': target, 'password': password}
          : {'phone': target, 'password': password},
      headers: deviceHeaders(),
    );
    return _applyAuth(data);
  }

  /// 验证码登录：手机号提交 sms_code，邮箱提交 code。
  Future<User> loginWithCode(String target, String code) async {
    final value = target.trim();
    final phone = !value.contains('@');
    final data = await _public(
      'POST',
      'auth/login',
      body: phone
          ? {'phone': value, 'sms_code': code.trim()}
          : {'email': value, 'code': code.trim()},
      headers: deviceHeaders(),
    );
    return _applyAuth(data);
  }

  /// 注册：email 与 phone 二选一；邮箱提交 code，手机号提交 sms_code。
  Future<User> register({
    String? email,
    String? phone,
    required String password,
    required String nickname,
    required String code,
  }) async {
    final mail = (email ?? '').trim();
    final mobile = (phone ?? '').trim();
    if (mail.isNotEmpty && mobile.isNotEmpty) {
      throw const ApiException('请只使用邮箱或手机号注册');
    }
    if (mail.isEmpty && mobile.isEmpty) {
      throw const ApiException('请填写邮箱或手机号');
    }
    final data = await _public(
      'POST',
      'auth/register',
      body: mobile.isNotEmpty
          ? {
              'phone': mobile,
              'password': password,
              'nickname': nickname.trim(),
              'sms_code': code.trim(),
            }
          : {
              'email': mail,
              'password': password,
              'nickname': nickname.trim(),
              'code': code.trim(),
            },
      headers: deviceHeaders(),
    );
    return _applyAuth(data);
  }

  /// 重置密码：手机号/邮箱 + 验证码 + 新密码；服务端成功后撤销全部会话。
  Future<void> resetPassword(
    String target,
    String code,
    String password,
  ) async {
    final value = target.trim();
    final phone = !value.contains('@');
    await _public(
      'POST',
      'auth/password/reset',
      body: phone
          ? {'phone': value, 'sms_code': code.trim(), 'password': password}
          : {'email': value, 'code': code.trim(), 'password': password},
    );
  }

  /// 当前账号的有效登录设备；当前设备由服务端标记 current=true。
  Future<List<Map<String, dynamic>>> sessions() async {
    final data = await authorized('auth/sessions');
    final raw = data['items'];
    if (raw is! List) throw const ApiException('服务返回的数据异常，请稍后重试');
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  /// 撤销指定设备；当前设备需使用退出登录。
  Future<void> revokeSession(String id) async {
    await authorized(
      'auth/sessions/${Uri.encodeComponent(id)}',
      method: 'DELETE',
    );
  }

  /// 读取隐私设置：allow_messages（是否允许他人发起新私信）、show_city（主页是否展示个人城市）。
  Future<Map<String, dynamic>> privacy() => authorized('users/privacy');

  Future<Map<String, dynamic>> savePrivacy({
    required bool allowMessages,
    required bool showCity,
  }) => authorized(
    'users/privacy',
    method: 'PUT',
    body: {'allow_messages': allowMessages, 'show_city': showCity},
  );

  /// 注销账号：密码二次确认；成功后服务端撤销全部会话并匿名化资料，本地同步清除。
  Future<void> deactivate(String password) async {
    final active = _session;
    if (active == null) throw const ApiException('请重新登录', status: 401);
    await _withAccess(
      (access) => transport.request(
        'POST',
        'auth/deactivate',
        body: {'password': password},
        bearer: access,
      ),
    );
    await _clear(active);
  }

  Future<User> me() async {
    final data = await authorized('users/profile');
    return User.fromJson(data);
  }

  /// 修改密码成功后服务端撤销全部会话，本地同步清除。
  /// 注意服务端成功响应为 `{data: []}`（不是对象），因此这里只校验信封而不解析 data。
  Future<void> changePassword(String oldPassword, String password) async {
    final active = _session;
    if (active == null) throw const ApiException('请重新登录', status: 401);
    await _withAccess(
      (access) => transport.request(
        'POST',
        'auth/password',
        body: {'old_password': oldPassword, 'password': password},
        bearer: access,
      ),
    );
    await _clear(active);
  }

  Future<int> logoutOthers() async {
    final data = await authorized(
      'auth/logout-others',
      method: 'POST',
      body: const <String, dynamic>{},
    );
    return asInt(data['revoked']);
  }

  /// 退出登录：服务端成功响应为 `{data: []}`（不是对象），因此只校验信封，
  /// 无论服务端成功还是失败都清除本地会话。
  Future<void> logout() async {
    final active = _session;
    if (active == null) return;
    try {
      await _withAccess(
        (access) => transport.request(
          'POST',
          'auth/logout',
          body: const <String, dynamic>{},
          bearer: access,
        ),
      );
    } finally {
      await _clear(active);
    }
  }

  /// 受保护请求：携带 Bearer，401 时刷新一次并以新令牌重放原请求。
  Future<Map<String, dynamic>> authorized(
    String path, {
    String? method,
    Map<String, dynamic>? body,
    Map<String, String>? query,
    Map<String, String> headers = const {},
  }) async {
    final verb = method ?? (body == null ? 'GET' : 'POST');
    final envelope = await _withAccess(
      (access) => transport.request(
        verb,
        path,
        body: body,
        bearer: access,
        headers: headers,
        query: query,
      ),
    );
    return dataOf(envelope);
  }

  /// 公开读接口：未登录匿名请求；已登录带令牌（以返回 `liked_by_me` / `is_mine` 等），
  /// 令牌失效且刷新失败时降级匿名读取，避免公开内容打不开。
  Future<Map<String, dynamic>> optional(
    String path, {
    Map<String, String>? query,
  }) async {
    if (!signedIn) {
      return dataOf(await transport.request('GET', path, query: query));
    }
    try {
      return await authorized(path, query: query);
    } on ApiException catch (error) {
      if (error.status != 401) rethrow;
      return dataOf(await transport.request('GET', path, query: query));
    }
  }

  /// multipart 上传（头像 / 作品图 / 封面 / 社区图片），401 时以同一份表单重放。
  Future<Map<String, dynamic>> upload(
    String path, {
    Map<String, String> fields = const {},
    MultipartFile? file,
    List<MultipartFile> files = const [],
    Map<String, String> headers = const {},
  }) async {
    final form = MultipartForm(fields: fields, file: file, files: files);
    final envelope = await _withAccess(
      (access) =>
          transport.upload(path, form, bearer: access, headers: headers),
    );
    return dataOf(envelope);
  }

  Future<Map<String, dynamic>> _public(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String> headers = const {},
  }) async {
    final envelope = await transport.request(
      method,
      path,
      body: body,
      headers: headers,
    );
    return dataOf(envelope);
  }

  Future<User> _applyAuth(Map<String, dynamic> data) async {
    final user = User.fromJson(asJsonMap(data['user']));
    final tokens = _tokensFrom(data);
    final persistent = await _store.write(tokens);
    _replaceSession(_Session(tokens, persistent));
    return user;
  }

  Tokens _tokensFrom(Map<String, dynamic> data) {
    final access = (data['access_token'] ?? '').toString();
    final refresh = (data['refresh_token'] ?? '').toString();
    if (access.isEmpty || refresh.isEmpty) {
      throw const ApiException('服务返回的数据异常，请稍后重试');
    }
    return Tokens(access, refresh);
  }

  Future<Map<String, dynamic>> _withAccess(
    Future<Map<String, dynamic>> Function(String access) send,
  ) async {
    final active = _session;
    if (active == null) throw const ApiException('请重新登录', status: 401);
    final original = active.tokens;
    try {
      return await send(original.access);
    } on ApiException catch (error) {
      if (error.status != 401) rethrow;
    }

    Tokens rotated;
    try {
      final current = _session;
      if (current == null || !identical(current, active)) {
        throw const ApiException('会话已变更', status: 401);
      }
      if (current.tokens.access != original.access) {
        rotated = current.tokens;
      } else {
        rotated = await _refresh(active, original);
      }
    } on ApiException catch (error) {
      if (error.status == 401) await _clear(active);
      rethrow;
    }

    try {
      return await send(rotated.access);
    } on ApiException catch (error) {
      if (error.status == 401) await _clear(active);
      rethrow;
    }
  }

  /// 单飞刷新：并发 401 只轮换一次 refresh token，其余调用等待同一结果。
  Future<Tokens> _refresh(_Session active, Tokens original) {
    final existing = _refreshFlight;
    if (existing != null) return existing;
    late final Future<Tokens> future;
    future = _performRefresh(active, original).whenComplete(() {
      if (identical(_refreshFlight, future)) _refreshFlight = null;
    });
    _refreshFlight = future;
    return future;
  }

  Future<Tokens> _performRefresh(_Session active, Tokens original) async {
    try {
      final envelope = await transport.request(
        'POST',
        'auth/refresh',
        body: {'refresh_token': original.refresh},
        headers: deviceHeaders(),
      );
      final next = _tokensFrom(dataOf(envelope));
      if (!identical(_session, active)) {
        throw const ApiException('会话已变更', status: 401);
      }
      active.persistent = await _store.write(next);
      active.tokens = next;
      return next;
    } on ApiException catch (error) {
      if (error.status == 401) await _clear(active);
      rethrow;
    }
  }

  Future<void> _clear(_Session active) async {
    if (!identical(_session, active)) return;
    _replaceSession(null);
    await _store.clear();
  }
}
