import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../models/creator_models.dart';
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
  });

  final User? user;
  final CreatorHistory? history;
  final bool restoring;
  final bool busy;
  final bool signedIn;
  final bool temporary;
  final String? error;
  final String? notice;

  AccountState copyWith({
    User? user,
    CreatorHistory? history,
    bool? restoring,
    bool? busy,
    bool? signedIn,
    bool? temporary,
    String? error,
    String? notice,
    bool clearUser = false,
    bool clearHistory = false,
    bool clearError = false,
    bool clearNotice = false,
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

  Future<void> sendCode(String email) {
    return _run((before) async {
      final isFile = await repository.sendCode(email.trim());
      return AccountState(
        user: before.user,
        notice: isFile
            ? '本地调试：验证码已写入 PHP 项目的 runtime/mail 目录，10 分钟内有效。'
            : '验证码已发送，请在 10 分钟内查收并填写。',
      );
    });
  }

  Future<void> login(String email, String password) {
    return _run((before) async {
      await repository.login(email.trim(), password);
      final user = await repository.me();
      return AccountState(user: user);
    });
  }

  Future<void> register({
    required String email,
    required String password,
    required String nickname,
    required String code,
  }) {
    return _run((before) async {
      final user = await repository.register(
        email: email.trim(),
        password: password,
        nickname: nickname.trim(),
        code: code,
      );
      return AccountState(user: user);
    });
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
      return AccountState(user: before.user, notice: '已退出其他设备的 $count 个会话');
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
      final detail = loggingOut
          ? '已在本机退出，未能确认服务端会话已撤销。'
          : failureMessage(error);
      result = repository.signedIn
          ? before.copyWith(
              restoring: false,
              busy: false,
              clearNotice: true,
              error: detail,
            )
          : AccountState(error: detail);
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
