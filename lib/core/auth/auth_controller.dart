import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../models/creator_models.dart';
import '../models/account_session.dart';
import '../models/user.dart';
import '../repositories/creator_repository.dart';
import 'auth_repository.dart';
import 'session_store.dart';

/// 账号页共享状态，对应 Android `AccountState`。
class AccountState {
  const AccountState({
    this.user,
    this.history,
    this.restoring = false,
    this.busy = false,
    this.signedIn = false,
    this.temporary = false,
    this.error,
    this.notice,
    this.sessions = const [],
    this.privacy,
  });

  final User? user;
  final CreatorHistory? history;
  final bool restoring;
  final bool busy;
  final bool signedIn;
  final bool temporary;
  final String? error;
  final String? notice;

  /// 登录设备列表；未加载时为空。
  final List<AccountSession> sessions;

  /// 隐私设置；null 表示尚未加载。
  final AccountPrivacy? privacy;

  AccountState copyWith({
    User? user,
    CreatorHistory? history,
    bool? restoring,
    bool? busy,
    bool? signedIn,
    bool? temporary,
    String? error,
    String? notice,
    List<AccountSession>? sessions,
    AccountPrivacy? privacy,
    bool clearUser = false,
    bool clearHistory = false,
    bool clearError = false,
    bool clearNotice = false,
    bool clearPrivacy = false,
    bool clearSessions = false,
  }) {
    return AccountState(
      user: clearUser ? null : (user ?? this.user),
      history: clearHistory ? null : (history ?? this.history),
      restoring: restoring ?? this.restoring,
      busy: busy ?? this.busy,
      signedIn: signedIn ?? this.signedIn,
      temporary: temporary ?? this.temporary,
      error: clearError ? null : (error ?? this.error),
      notice: clearNotice ? null : (notice ?? this.notice),
      sessions: clearSessions ? const [] : (sessions ?? this.sessions),
      privacy: clearPrivacy ? null : (privacy ?? this.privacy),
    );
  }
}

/// 全局账号控制器：登录 / 注册 / 资料 / 密码 / 创作者申请与账号状态展示，
/// 对齐 Android `AuthViewModel`。`repository` 同时供各功能仓库复用。
class AuthController extends ChangeNotifier {
  AuthController({AuthRepository? repository})
    : repository =
          repository ??
          AuthRepository(
            transport: HttpApi(),
            store: SecureSessionStore(origin: HttpApi.configuredBaseUrl.trim()),
          ) {
    _creators = CreatorRepository(this.repository);
  }

  final AuthRepository repository;
  late final CreatorRepository _creators;

  AccountState _state = const AccountState(restoring: true);
  AccountState get state => _state;

  void _emit(AccountState next) {
    _state = next;
    notifyListeners();
  }

  void dismissMessage() {
    if (_state.busy) return;
    if (_state.error == null && _state.notice == null) return;
    _emit(_state.copyWith(clearError: true, clearNotice: true));
  }

  Future<void> restore() {
    return _run((before) async {
      final user = await repository.restore();
      return AccountState(user: user);
    });
  }

  /// 发送验证码：邮箱写 runtime/mail，手机号写 runtime/sms（本地 file 驱动）。
  Future<void> sendCode(String target) {
    return _run((before) async {
      final value = target.trim();
      final phone = !value.contains('@');
      final isFile = await repository.sendCode(value);
      final dir = phone ? 'runtime/sms' : 'runtime/mail';
      return AccountState(
        user: before.user,
        notice: isFile
            ? '本地调试：验证码已写入 PHP 项目的 $dir 目录，10 分钟内有效。'
            : '验证码已发送，请在 10 分钟内查收并填写。',
      );
    });
  }

  /// 密码登录：支持邮箱或手机号；登录后拉取完整资料（头像等不在登录响应中）。
  Future<void> login(String identifier, String password) {
    return _run((before) async {
      await repository.login(identifier.trim(), password);
      final user = await repository.me();
      return AccountState(user: user);
    });
  }

  /// 验证码登录（手机号短信 / 邮箱邮件验证码），登录后拉取完整资料。
  Future<void> loginWithCode(String target, String code) {
    return _run((before) async {
      await repository.loginWithCode(target.trim(), code);
      final user = await repository.me();
      return AccountState(user: user);
    });
  }

  Future<void> register({
    String? email,
    String? phone,
    required String password,
    required String nickname,
    required String code,
  }) {
    return _run((before) async {
      final user = await repository.register(
        email: email,
        phone: phone,
        password: password,
        nickname: nickname.trim(),
        code: code,
      );
      return AccountState(user: user);
    });
  }

  /// 重置密码：未登录状态使用；成功后服务端撤销该账号全部会话。
  Future<void> resetPassword(String target, String code, String password) {
    return _run((before) async {
      await repository.resetPassword(target.trim(), code, password);
      return AccountState(
        user: before.user,
        notice: '密码已重置，请使用新密码登录。',
      );
    });
  }

  Future<void> loadSessions() {
    return _run((before) async {
      final raw = await repository.sessions();
      return AccountState(
        user: before.user,
        sessions: raw.map(AccountSession.fromJson).toList(growable: false),
      );
    });
  }

  Future<void> revokeSession(String id) {
    return _run((before) async {
      await repository.revokeSession(id);
      final raw = await repository.sessions();
      return AccountState(
        user: before.user,
        notice: '已退出该设备',
        sessions: raw.map(AccountSession.fromJson).toList(growable: false),
      );
    });
  }

  Future<void> loadPrivacy() {
    return _run((before) async {
      final data = await repository.privacy();
      return AccountState(user: before.user, privacy: AccountPrivacy.fromJson(data));
    });
  }

  Future<void> savePrivacy({
    required bool allowMessages,
    required bool showCity,
  }) {
    return _run((before) async {
      final data = await repository.savePrivacy(
        allowMessages: allowMessages,
        showCity: showCity,
      );
      return AccountState(
        user: before.user,
        privacy: AccountPrivacy.fromJson(data),
        notice: '隐私设置已保存',
      );
    });
  }

  /// 注销账号：密码二次确认成功后清除会话与本地账号状态。
  Future<void> deactivate(String password) {
    return _run((before) async {
      await repository.deactivate(password);
      return const AccountState(notice: '账号已注销');
    }, loggingOut: true);
  }

  Future<void> refreshProfile() {
    return _run((before) async {
      final user = await repository.me();
      return AccountState(user: user);
    });
  }

  Future<void> saveProfile({
    required String name,
    required String city,
    required String bio,
    Uint8List? jpeg,
    bool remove = false,
  }) {
    return _run((before) async {
      final data = await repository.upload(
        'users/profile',
        fields: {
          'nickname': name.trim(),
          'city': city.trim(),
          'bio': bio.trim(),
          'remove_avatar': remove ? '1' : '0',
        },
        file: jpeg == null ? null : MultipartFile(field: 'avatar', bytes: jpeg),
      );
      return AccountState(user: User.fromJson(data), notice: '资料已保存');
    });
  }

  Future<void> changePassword(String oldPassword, String password) {
    return _run((before) async {
      await repository.changePassword(oldPassword, password);
      return const AccountState(notice: '密码已修改，请重新登录');
    });
  }

  Future<void> logoutOthers() {
    return _run((before) async {
      final count = await repository.logoutOthers();
      var sessions = before.sessions;
      try {
        sessions = (await repository.sessions())
            .map(AccountSession.fromJson)
            .toList(growable: false);
      } catch (_) {
        // 退出已成功；会话列表刷新失败不回滚结果，下次进入设备页会重新加载。
      }
      return AccountState(
        user: before.user,
        notice: '已退出其他设备的 $count 个会话',
        sessions: sessions,
      );
    });
  }

  Future<void> loadHistory() {
    return _run((before) async {
      final user = await repository.me();
      final history = await _creators.mine();
      return AccountState(user: user, history: history);
    });
  }

  /// 修改已通过的创作者资料，成功后刷新入驻记录与公开主页资料。
  Future<void> updateCreatorProfile({
    required int profileId,
    required String name,
    required String city,
    required String title,
    required String bio,
    int? priceFen,
  }) {
    return _run((before) async {
      await _creators.updateProfile(
        profileId: profileId,
        displayName: name,
        serviceCity: city,
        introduction: bio,
        serviceTitle: title,
        priceFen: priceFen,
      );
      try {
        final history = await _creators.mine();
        return AccountState(
          user: before.user,
          notice: '创作者资料已更新',
          history: history,
        );
      } catch (_) {
        if (!repository.signedIn) rethrow;
        return AccountState(user: before.user, notice: '创作者资料已更新，请刷新查看');
      }
    });
  }

  Future<void> applyCreator(Map<String, String> fields, Uint8List jpeg) {
    return _run((before) async {
      await _creators.submit(fields, jpeg);
      try {
        final history = await _creators.mine();
        return AccountState(
          user: before.user,
          notice: '申请已提交',
          history: history,
        );
      } catch (_) {
        if (!repository.signedIn) rethrow;
        return AccountState(user: before.user, notice: '申请已提交，请刷新查看进度');
      }
    });
  }

  Future<void> logout() {
    return _run((before) async {
      await repository.logout();
      return const AccountState();
    }, loggingOut: true);
  }

  Future<void> _run(
    Future<AccountState> Function(AccountState before) action, {
    bool loggingOut = false,
  }) async {
    final before = _state;
    if (before.busy) return;
    _emit(before.copyWith(busy: true, clearError: true, clearNotice: true));

    AccountState result;
    try {
      result = await action(before);
    } catch (error) {
      final detail = repository.signedIn
          ? failureMessage(error)
          : loggingOut
          ? '已在本机退出，未能确认服务端会话已撤销。'
          : failureMessage(error);
      if (repository.signedIn) {
        result = before.copyWith(
          restoring: false,
          busy: false,
          clearNotice: true,
          error: detail,
        );
      } else {
        result = AccountState(notice: loggingOut ? before.notice : null, error: detail);
      }
    }
    _emit(
      result.copyWith(
        restoring: false,
        busy: false,
        signedIn: repository.signedIn,
        temporary: repository.temporary,
      ),
    );
  }
}
