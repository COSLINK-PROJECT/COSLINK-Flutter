import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/state/app_scope.dart';
import '../../shared/widgets/detail_scaffold.dart';

/// 邮箱规则：trim 后长度 3–120 且包含 `@`，与 Android 端一致。
bool isValidEmail(String input) {
  final email = input.trim();
  return email.length >= 3 && email.length <= 120 && email.contains('@');
}

/// 密码规则：UTF-8 字节数 10–72（中文 3 字节、emoji 4 字节），与 Android 端一致。
bool isValidPassword(String password) {
  final bytes = utf8.encode(password).length;
  return bytes >= 10 && bytes <= 72;
}

/// 内嵌登录 / 注册卡片：读取 `context.auth`，不包 Scaffold，
/// 供「我的」、社区发帖 / 详情、预约、消息与聊天等页面复用。
class AuthForm extends StatefulWidget {
  const AuthForm({super.key});

  @override
  State<AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<AuthForm> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _nicknameController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _register = false;

  @override
  void dispose() {
    _emailController.dispose();
    _nicknameController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _toggleMode() {
    final auth = context.auth;
    setState(() {
      _register = !_register;
      _codeController.clear();
      _passwordController.clear();
    });
    auth.dismissMessage();
  }

  void _onEmailChanged(String value) {
    _codeController.clear();
    context.auth.dismissMessage();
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

  Future<void> _sendCode() async {
    FocusScope.of(context).unfocus();
    await context.auth.sendCode(_emailController.text.trim());
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final auth = context.auth;
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (_register) {
      await auth.register(
        email: email,
        password: password,
        nickname: _nicknameController.text.trim(),
        code: _codeController.text,
      );
    } else {
      await auth.login(email, password);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    final enabled = !state.busy;

    final email = _emailController.text;
    final password = _passwordController.text;
    final code = _codeController.text;
    final emailValid = isValidEmail(email);
    final passwordValid = isValidPassword(password);
    final ready =
        emailValid &&
        passwordValid &&
        (!_register ||
            (_nicknameController.text.trim().isNotEmpty && code.length == 6));
    final showPasswordHint =
        _register || (password.isNotEmpty && !passwordValid);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outline),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withAlpha(14),
            blurRadius: 20,
            spreadRadius: -8,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _register ? '创建账号' : '邮箱登录',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton(
                onPressed: enabled ? _toggleMode : null,
                child: Text(_register ? '返回登录' : '注册账号'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppTextField(
            key: const ValueKey('auth-email'),
            label: '邮箱',
            controller: _emailController,
            enabled: enabled,
            keyboardType: TextInputType.emailAddress,
            onChanged: _onEmailChanged,
          ),
          if (_register) ...[
            const SizedBox(height: 10),
            AppTextField(
              key: const ValueKey('auth-nickname'),
              label: '昵称',
              controller: _nicknameController,
              enabled: enabled,
              maxLength: 60,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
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
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: enabled && emailValid ? _sendCode : null,
                  child: const Text('发送验证码'),
                ),
              ],
            ),
            if (state.notice != null) ...[
              const SizedBox(height: 8),
              Text(
                state.notice!,
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
            ],
          ],
          const SizedBox(height: 10),
          AppTextField(
            key: const ValueKey('auth-password'),
            label: '密码',
            controller: _passwordController,
            enabled: enabled,
            obscureText: true,
            onChanged: (_) => setState(() {}),
          ),
          if (showPasswordHint) ...[
            const SizedBox(height: 6),
            Text(
              '密码长度为 10–72 字节',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
          ],
          if (!_register && state.notice != null) ...[
            const SizedBox(height: 10),
            Text(
              state.notice!,
              style: TextStyle(color: scheme.primary, fontSize: 13),
            ),
          ],
          if (state.error != null) ...[
            const SizedBox(height: 10),
            Text(
              state.error!,
              style: TextStyle(color: scheme.error, fontSize: 13),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton(
            onPressed: enabled && ready ? _submit : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(state.busy ? '处理中…' : (_register ? '注册并登录' : '登录')),
          ),
        ],
      ),
    );
  }
}
