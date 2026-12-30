import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/detail_scaffold.dart';

/// 邮箱规则：trim 后长度 3–120 且包含 `@`，与 Android 端一致。
bool isValidEmail(String input) {
  final email = input.trim();
  return email.length >= 3 && email.length <= 120 && email.contains('@');
}

/// 手机号规则：11 位中国大陆手机号（1[3-9] 开头），与服务端校验一致。
bool isValidPhone(String input) {
  return RegExp(r'^1[3-9]\d{9}$').hasMatch(input.trim());
}

/// 账号标识：邮箱或手机号任一合法即可（密码登录输入框）。
bool isValidAccount(String input) {
  final value = input.trim();
  return isValidEmail(value) || isValidPhone(value);
}

/// 密码规则：UTF-8 字节数 10–72（中文 3 字节、emoji 4 字节），与 Android 端一致。
bool isValidPassword(String password) {
  final bytes = utf8.encode(password).length;
  return bytes >= 10 && bytes <= 72;
}

enum _AuthMode { login, code, register, reset }

enum _Channel { email, phone }

/// 内嵌账号卡片：密码登录 / 验证码登录 / 注册 / 找回密码。
/// 读取 `context.auth`，不包 Scaffold，供「我的」、社区、预约、消息等页面复用。
/// 登录支持邮箱或手机号；短信验证码本地写入 PHP `runtime/sms`，邮件验证码写入 `runtime/mail`。
class AuthForm extends StatefulWidget {
  const AuthForm({super.key});

  @override
  State<AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<AuthForm> {
  final TextEditingController _accountController = TextEditingController();
  final TextEditingController _targetController = TextEditingController();
  final TextEditingController _nicknameController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  _AuthMode _mode = _AuthMode.login;
  _Channel _channel = _Channel.email;

  @override
  void dispose() {
    _accountController.dispose();
    _targetController.dispose();
    _nicknameController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _dismiss() => context.auth.dismissMessage();

  void _switchMode(_AuthMode mode) {
    _dismiss();
    setState(() {
      _mode = mode;
      _codeController.clear();
      _passwordController.clear();
      _confirmController.clear();
      // 验证码登录默认短信；邮箱验证码可手动切换通道。找回密码默认邮箱。
      if (mode == _AuthMode.code) _channel = _Channel.phone;
      if (mode == _AuthMode.reset) _channel = _Channel.email;
    });
  }

  void _switchChannel(_Channel channel) {
    if (_channel == channel) return;
    _dismiss();
    setState(() {
      _channel = channel;
      _targetController.clear();
      _codeController.clear();
    });
  }

  void _onTargetChanged(String value) {
    _dismiss();
    setState(() {});
  }

  void _onCodeChanged(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    final code = digits.length > 6 ? digits.substring(0, 6) : digits;
    if (code != value) {
      _codeController.value = TextEditingValue(
        text: code,
        selection: TextSelection.collapsed(offset: code.length),
      );
    }
    setState(() {});
  }

  bool get _targetIsPhone =>
      _mode != _AuthMode.login && _channel == _Channel.phone;

  String get _targetLabel => _targetIsPhone ? '手机号' : '邮箱';

  String get _target => _targetController.text.trim();

  bool get _targetValid =>
      _targetIsPhone ? isValidPhone(_target) : isValidEmail(_target);

  Future<void> _sendCode() async {
    FocusScope.of(context).unfocus();
    if (!_targetValid) return;
    await context.auth.sendCode(_target);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final auth = context.auth;
    switch (_mode) {
      case _AuthMode.login:
        await auth.login(
          _accountController.text.trim(),
          _passwordController.text,
        );
      case _AuthMode.code:
        await auth.loginWithCode(_target, _codeController.text);
      case _AuthMode.register:
        await auth.register(
          email: _channel == _Channel.email ? _target : null,
          phone: _channel == _Channel.phone ? _target : null,
          password: _passwordController.text,
          nickname: _nicknameController.text.trim(),
          code: _codeController.text,
        );
      case _AuthMode.reset:
        await auth.resetPassword(
          _target,
          _codeController.text,
          _passwordController.text,
        );
        if (!mounted) return;
        if (auth.state.error == null &&
            auth.state.notice == '密码已重置，请使用新密码登录。') {
          FocusScope.of(context).unfocus();
          setState(() {
            _mode = _AuthMode.login;
            _accountController.text = _target;
            _passwordController.clear();
            _confirmController.clear();
            _codeController.clear();
          });
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    final enabled = !state.busy;

    final account = _accountController.text;
    final target = _targetController.text;
    final password = _passwordController.text;
    final confirm = _confirmController.text;
    final code = _codeController.text;
    final passwordValid = isValidPassword(password);
    final codeValid = code.length == 6;
    final targetValid = _targetValid;

    // 登录、验证码登录、注册、找回密码各自的必填条件。
    final ready = switch (_mode) {
      _AuthMode.login => isValidAccount(account) && passwordValid,
      _AuthMode.code => targetValid && codeValid,
      _AuthMode.register =>
        targetValid &&
            _nicknameController.text.trim().isNotEmpty &&
            codeValid &&
            passwordValid,
      _AuthMode.reset =>
        targetValid && codeValid && passwordValid && confirm == password,
    };

    final showPasswordHint = switch (_mode) {
      _AuthMode.login => password.isNotEmpty && !passwordValid,
      _AuthMode.register || _AuthMode.reset => true,
      _AuthMode.code => false,
    };
    final showAccountHint =
        _mode == _AuthMode.login &&
        account.trim().isNotEmpty &&
        !isValidAccount(account);
    final showTargetHint =
        _mode != _AuthMode.login && target.trim().isNotEmpty && !targetValid;
    final mismatch =
        _mode == _AuthMode.reset && confirm.isNotEmpty && confirm != password;
    final title = switch (_mode) {
      _AuthMode.login => '账号登录',
      _AuthMode.code => '验证码登录',
      _AuthMode.register => '创建账号',
      _AuthMode.reset => '重置密码',
    };
    final submitLabel = switch (_mode) {
      _AuthMode.login => '登录',
      _AuthMode.code => '验证码登录',
      _AuthMode.register => '注册并登录',
      _AuthMode.reset => '重置密码',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(CoslinkSpace.lg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: CoslinkRadius.cardAll,
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 20,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('auth-secondary'),
                onPressed: enabled
                    ? () => _switchMode(
                        _mode == _AuthMode.login || _mode == _AuthMode.code
                            ? _AuthMode.register
                            : _AuthMode.login,
                      )
                    : null,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  _mode == _AuthMode.login || _mode == _AuthMode.code
                      ? '注册账号'
                      : '返回登录',
                ),
              ),
            ],
          ),
          if (_mode == _AuthMode.login || _mode == _AuthMode.code) ...[
            const SizedBox(height: CoslinkSpace.xxs),
            Row(
              children: [
                TextButton(
                  key: const ValueKey('auth-mode-code'),
                  onPressed: enabled
                      ? () => _switchMode(
                          _mode == _AuthMode.login
                              ? _AuthMode.code
                              : _AuthMode.login,
                        )
                      : null,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(_mode == _AuthMode.login ? '验证码登录' : '密码登录'),
                ),
                const SizedBox(width: CoslinkSpace.sm),
                TextButton(
                  key: const ValueKey('auth-mode-reset'),
                  onPressed: enabled
                      ? () => _switchMode(_AuthMode.reset)
                      : null,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('忘记密码？'),
                ),
              ],
            ),
          ],
          if (_mode != _AuthMode.login) ...[
            const SizedBox(height: CoslinkSpace.md),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final option in _Channel.values)
                  ChoiceChip(
                    key: ValueKey(
                      'auth-channel-${option == _Channel.email ? 'email' : 'phone'}',
                    ),
                    label: Text(switch (_mode) {
                      _AuthMode.code || _AuthMode.reset =>
                        option == _Channel.phone ? '手机号' : '邮箱',
                      _AuthMode.register =>
                        option == _Channel.phone ? '手机号注册' : '邮箱注册',
                      _AuthMode.login => '',
                    }),
                    selected: _channel == option,
                    onSelected: enabled ? (_) => _switchChannel(option) : null,
                  ),
              ],
            ),
          ],
          const SizedBox(height: CoslinkSpace.md),
          if (_mode == _AuthMode.login)
            AppTextField(
              key: const ValueKey('auth-account'),
              label: '邮箱或手机号',
              controller: _accountController,
              enabled: enabled,
              keyboardType: TextInputType.emailAddress,
              maxLength: 120,
              onChanged: (_) {
                _dismiss();
                setState(() {});
              },
            )
          else
            AppTextField(
              key: const ValueKey('auth-target'),
              label: _targetLabel,
              controller: _targetController,
              enabled: enabled,
              keyboardType: _targetIsPhone
                  ? TextInputType.phone
                  : TextInputType.emailAddress,
              maxLength: _targetIsPhone ? 11 : 120,
              onChanged: _onTargetChanged,
            ),
          if (showAccountHint) ...[
            const SizedBox(height: 6),
            Text(
              '请输入正确的邮箱或 11 位手机号',
              style: TextStyle(color: scheme.error, fontSize: 12.5),
            ),
          ],
          if (showTargetHint) ...[
            const SizedBox(height: 6),
            Text(
              _targetIsPhone ? '请输入正确的 11 位手机号' : '请输入正确的邮箱',
              style: TextStyle(color: scheme.error, fontSize: 12.5),
            ),
          ],
          if (_mode == _AuthMode.register) ...[
            const SizedBox(height: CoslinkSpace.md),
            AppTextField(
              key: const ValueKey('auth-nickname'),
              label: '昵称',
              controller: _nicknameController,
              enabled: enabled,
              maxLength: 60,
              onChanged: (_) {
                _dismiss();
                setState(() {});
              },
            ),
          ],
          if (_mode != _AuthMode.login) ...[
            const SizedBox(height: CoslinkSpace.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: AppTextField(
                    key: const ValueKey('auth-code'),
                    label: '验证码',
                    controller: _codeController,
                    enabled: enabled,
                    keyboardType: TextInputType.number,
                    onChanged: _onCodeChanged,
                  ),
                ),
                const SizedBox(width: CoslinkSpace.sm),
                FilledButton.tonal(
                  key: const ValueKey('auth-send-code'),
                  onPressed: enabled && targetValid ? _sendCode : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    backgroundColor: scheme.secondaryContainer,
                    foregroundColor: scheme.onSecondaryContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        CoslinkRadius.control,
                      ),
                    ),
                  ),
                  child: const Text('发送验证码'),
                ),
              ],
            ),
          ],
          if (_mode != _AuthMode.code) ...[
            const SizedBox(height: CoslinkSpace.md),
            AppTextField(
              key: const ValueKey('auth-password'),
              label: _mode == _AuthMode.reset ? '新密码' : '密码',
              controller: _passwordController,
              enabled: enabled,
              obscureText: true,
              onChanged: (_) {
                _dismiss();
                setState(() {});
              },
            ),
          ],
          if (_mode == _AuthMode.reset) ...[
            const SizedBox(height: CoslinkSpace.md),
            AppTextField(
              key: const ValueKey('auth-confirm'),
              label: '确认新密码',
              controller: _confirmController,
              enabled: enabled,
              obscureText: true,
              onChanged: (_) {
                _dismiss();
                setState(() {});
              },
            ),
          ],
          if (showPasswordHint) ...[
            const SizedBox(height: 6),
            Text(
              _mode == _AuthMode.reset
                  ? '密码长度为 10–72 字节，新密码不能与原密码相同'
                  : '密码长度为 10–72 字节',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
          ],
          if (mismatch) ...[
            const SizedBox(height: 6),
            Text(
              '两次密码不一致',
              style: TextStyle(color: scheme.error, fontSize: 12.5),
            ),
          ],
          if (state.notice != null) ...[
            const SizedBox(height: CoslinkSpace.md),
            Text(
              state.notice!,
              style: TextStyle(
                color: scheme.primary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ],
          if (state.error != null) ...[
            const SizedBox(height: CoslinkSpace.md),
            Text(
              state.error!,
              style: TextStyle(color: scheme.error, fontSize: 13, height: 1.45),
            ),
          ],
          const SizedBox(height: CoslinkSpace.base),
          FilledButton(
            key: const ValueKey('auth-submit'),
            onPressed: enabled && ready ? _submit : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(CoslinkRadius.control),
              ),
            ),
            child: Text(state.busy ? '处理中…' : submitLabel),
          ),
          if (_mode == _AuthMode.login) ...[
            const SizedBox(height: CoslinkSpace.sm),
            Text(
              '未注册手机号或邮箱请先注册；登录即表示同意账号安全与隐私规则。',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
