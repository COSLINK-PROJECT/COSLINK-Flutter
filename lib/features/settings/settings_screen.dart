import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/account_session.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../auth/auth_form.dart';

/// 账号切换时销毁整个表单，包括密码、设备列表和未完成的请求结果。
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.auth;
    final state = auth.state;
    final user = state.user;
    if (!state.signedIn || user == null) {
      return DetailScaffold(
        title: '设置与账号安全',
        children: [
          const SizedBox(height: 24),
          Text(state.error ?? '请先登录后管理账号与安全设置。'),
        ],
      );
    }
    return _AccountSettings(key: ValueKey((auth, user.id)), userId: user.id);
  }
}

class _AccountSettings extends StatefulWidget {
  const _AccountSettings({required super.key, required this.userId});
  final int userId;

  @override
  State<_AccountSettings> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<_AccountSettings> {
  static const _themeLabels = <String>['跟随系统', '浅色', '深色'];

  final TextEditingController _oldController = TextEditingController();
  final TextEditingController _nextController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  final _deactivatePassword = TextEditingController();
  List<AccountSession>? _devices;
  AccountPrivacy? _privacy;
  String? _deviceError, _privacyError;
  bool _loadingDevices = false, _loadingPrivacy = false;
  bool _started = false, _submitting = false, _closing = false;

  bool get _active =>
      mounted &&
      context.auth.state.signedIn &&
      context.auth.state.user?.id == widget.userId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _refresh();
  }

  Future<void> _refresh() async {
    if (_submitting) return;
    await Future.wait([_loadDevices(), _updatePrivacy()]);
  }

  Future<void> _loadDevices() async {
    if (_loadingDevices) return;
    setState(() {
      _loadingDevices = true;
      _deviceError = null;
    });
    try {
      final devices = await context.auth.repository.sessions();
      if (_active) {
        setState(
          () => _devices = devices.map(AccountSession.fromJson).toList(),
        );
      }
    } catch (e) {
      if (_active) setState(() => _deviceError = failureMessage(e));
    } finally {
      if (_active) setState(() => _loadingDevices = false);
    }
  }

  Future<void> _updatePrivacy({bool? messages, bool? city}) async {
    if (_loadingPrivacy) return;
    final repo = context.auth.repository;
    setState(() {
      _loadingPrivacy = true;
      _privacyError = null;
    });
    try {
      final settings = messages == null && city == null
          ? await repo.privacy()
          : await repo.savePrivacy(
              allowMessages: messages ?? _privacy!.allowMessages,
              showCity: city ?? _privacy!.showCity,
            );
      if (_active) setState(() => _privacy = AccountPrivacy.fromJson(settings));
    } catch (e) {
      if (_active) setState(() => _privacyError = failureMessage(e));
    } finally {
      if (_active) setState(() => _loadingPrivacy = false);
    }
  }

  @override
  void dispose() {
    _deactivatePassword.dispose();
    _oldController.dispose();
    _nextController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: Text(action),
          ),
        ],
      ),
    );
    return result == true && mounted && _active && !context.auth.state.busy;
  }

  Future<void> _logoutDevices([AccountSession? device]) async {
    final auth = context.auth;
    if (!await _confirm(
      device == null ? '退出其他设备？' : '撤销设备登录？',
      device == null ? '仅保留当前设备的登录状态。' : '「${device.deviceName}」需要重新登录。',
      device == null ? '确认退出' : '确认撤销',
    )) {
      return;
    }
    setState(() {
      _submitting = true;
      _deviceError = null;
    });
    try {
      if (device == null) {
        await auth.logoutOthers();
        if (!_active) return;
        if (auth.state.error != null) {
          setState(() => _deviceError = auth.state.error);
          return;
        }
      } else {
        auth.dismissMessage();
        await auth.repository.revokeSession(device.id);
        if (!_active) return;
      }
      setState(
        () => _devices = _devices
            ?.where((d) => device == null ? d.current : d.id != device.id)
            .toList(),
      );
      if (device != null) await _loadDevices();
    } catch (e) {
      if (_active) setState(() => _deviceError = failureMessage(e));
    } finally {
      if (_active) setState(() => _submitting = false);
    }
  }

  Future<void> _submit({bool closeAccount = false}) async {
    final auth = context.auth;
    FocusScope.of(context).unfocus();
    if (closeAccount &&
        !await _confirm(
          '确认注销账号？',
          '注销后无法恢复，个人资料将匿名化，所有设备都会退出。预约、评价和消息等历史记录仍会保留。',
          '确认注销',
        )) {
      return;
    }
    if (!mounted) return;
    // 成功后 controller 会切到未登录态并移除本表单；先捕获导航器与提示条，
    // 保证即使本页先被替换，也能关闭路由并给出重新登录提示。
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final route = ModalRoute.of(context);
    setState(() {
      _submitting = true;
      _closing = closeAccount;
    });
    if (closeAccount) {
      await auth.deactivate(_deactivatePassword.text);
    } else {
      await auth.changePassword(_oldController.text, _nextController.text);
    }
    final state = auth.state;
    if (!state.signedIn && state.error == null) {
      if (!navigator.mounted ||
          !messenger.mounted ||
          route?.isCurrent != true) {
        return;
      }
      if (navigator.canPop()) navigator.pop();
      messenger.showSnackBar(
        SnackBar(content: Text(closeAccount ? '账号已注销' : '密码已修改，请重新登录')),
      );
      return;
    }
    if (mounted) setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    final heading = TextStyle(
      color: scheme.onSurface,
      fontSize: 16,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.1,
    );
    final note = TextStyle(
      color: scheme.onSurfaceVariant,
      fontSize: 12.5,
      height: 1.55,
    );
    final error = TextStyle(color: scheme.error, fontSize: 13, height: 1.45);
    final enabled = !state.busy && !_submitting;
    final oldPassword = _oldController.text;
    final nextPassword = _nextController.text;
    final confirmPassword = _confirmController.text;
    final mismatch =
        confirmPassword.isNotEmpty && nextPassword != confirmPassword;
    final canChangePassword =
        enabled &&
        oldPassword.isNotEmpty &&
        isValidPassword(nextPassword) &&
        nextPassword == confirmPassword;
    final themeMode = context.theme.mode;

    return DetailScaffold(
      title: '设置与账号安全',
      onRefresh: _refresh,
      children: [
        Text(
          '当前账号',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          state.user?.accountLabel ?? '',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
        const SizedBox(height: CoslinkSpace.lg),
        const Divider(height: 1),
        const SizedBox(height: CoslinkSpace.lg),
        Text('外观', style: heading),
        const SizedBox(height: CoslinkSpace.md),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < _themeLabels.length; i++)
              FilterChip(
                label: Text(_themeLabels[i]),
                selected: themeMode == i,
                onSelected: (_) => context.theme.setMode(i),
              ),
          ],
        ),
        const SizedBox(height: CoslinkSpace.xl),
        const Divider(height: 1),
        const SizedBox(height: CoslinkSpace.lg),
        Text('隐私设置', style: heading),
        if (_loadingPrivacy) ...[
          const SizedBox(height: CoslinkSpace.md),
          const LinearProgressIndicator(),
        ],
        if (_privacyError != null) ...[
          const SizedBox(height: CoslinkSpace.sm),
          Text(_privacyError!, style: error),
        ],
        if (_privacy == null && !_loadingPrivacy)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _updatePrivacy,
              child: const Text('重新加载隐私设置'),
            ),
          ),
        if (_privacy != null) ...[
          const SizedBox(height: CoslinkSpace.xs),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '允许他人向我发起新私信',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: Text('已有会话和预约联系不受影响。', style: note),
            value: _privacy!.allowMessages,
            onChanged: enabled && !_loadingPrivacy
                ? (v) => _updatePrivacy(messages: v)
                : null,
          ),
          const Divider(height: 1),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '在创作者主页公开个人城市',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: Text('服务城市始终公开。', style: note),
            value: _privacy!.showCity,
            onChanged: enabled && !_loadingPrivacy
                ? (v) => _updatePrivacy(city: v)
                : null,
          ),
        ],
        const SizedBox(height: CoslinkSpace.xl),
        const Divider(height: 1),
        const SizedBox(height: CoslinkSpace.lg),
        Text('登录设备', style: heading),
        if (_loadingDevices) ...[
          const SizedBox(height: CoslinkSpace.md),
          const LinearProgressIndicator(),
        ],
        if (_deviceError != null) ...[
          const SizedBox(height: CoslinkSpace.sm),
          Text(_deviceError!, style: error),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: enabled ? _loadDevices : null,
              child: const Text('重新加载设备'),
            ),
          ),
        ],
        if (_devices?.isEmpty == true) ...[
          const SizedBox(height: CoslinkSpace.md),
          Text('暂无登录设备', style: note),
        ],
        for (final d in _devices ?? const <AccountSession>[]) ...[
          const SizedBox(height: CoslinkSpace.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  d.deviceName,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (d.current)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(CoslinkRadius.pill),
                  ),
                  child: Text(
                    '当前设备',
                    style: TextStyle(
                      color: scheme.onSecondaryContainer,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                TextButton(
                  onPressed: enabled && !_loadingDevices
                      ? () => _logoutDevices(d)
                      : null,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('撤销登录'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            "${d.platformLabel} · IP ${d.ip.isEmpty ? '—' : d.ip}\n最近活跃 ${d.activeTime}\n登录 ${d.loginTime} · 到期 ${formatDateTime(d.expiresAt)}",
            style: note,
          ),
          const SizedBox(height: CoslinkSpace.md),
          const Divider(height: 1),
        ],
        const SizedBox(height: CoslinkSpace.base),
        OutlinedButton(
          onPressed: enabled && !_loadingDevices ? _logoutDevices : null,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CoslinkRadius.control),
            ),
          ),
          child: const Text('退出其他设备'),
        ),
        if (state.notice != null) ...[
          const SizedBox(height: CoslinkSpace.md),
          Text(
            state.notice!,
            style: TextStyle(color: scheme.primary, fontSize: 13, height: 1.45),
          ),
        ],
        const SizedBox(height: CoslinkSpace.xl),
        const Divider(height: 1),
        const SizedBox(height: CoslinkSpace.lg),
        Text('修改密码', style: heading),
        const SizedBox(height: CoslinkSpace.sm),
        Text('新密码需 10–72 字节。修改后所有设备均须重新登录。', style: note),
        const SizedBox(height: CoslinkSpace.md),
        AppTextField(
          label: '原密码',
          controller: _oldController,
          enabled: enabled,
          obscureText: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: CoslinkSpace.md),
        AppTextField(
          label: '新密码',
          controller: _nextController,
          enabled: enabled,
          obscureText: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: CoslinkSpace.md),
        AppTextField(
          label: '确认新密码',
          controller: _confirmController,
          enabled: enabled,
          obscureText: true,
          onChanged: (_) => setState(() {}),
        ),
        if (mismatch) ...[
          const SizedBox(height: CoslinkSpace.sm),
          Text(
            '两次密码不一致',
            style: TextStyle(color: scheme.error, fontSize: 12.5),
          ),
        ],
        if (state.error != null &&
            !_closing &&
            state.error != _deviceError) ...[
          const SizedBox(height: CoslinkSpace.md),
          Text(state.error!, style: error),
        ],
        const SizedBox(height: CoslinkSpace.base),
        FilledButton(
          onPressed: canChangePassword ? _submit : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CoslinkRadius.control),
            ),
          ),
          child: const Text('确认修改密码'),
        ),
        const SizedBox(height: CoslinkSpace.xl),
        const Divider(height: 1),
        const SizedBox(height: CoslinkSpace.lg),
        Text('注销账号', style: heading.copyWith(color: scheme.error)),
        const SizedBox(height: CoslinkSpace.sm),
        Text('注销不可恢复。请输入当前密码，再确认注销。', style: note),
        const SizedBox(height: CoslinkSpace.md),
        AppTextField(
          key: const ValueKey('deactivate-password'),
          label: '当前密码',
          controller: _deactivatePassword,
          enabled: enabled,
          obscureText: true,
          onChanged: (_) => setState(() {}),
        ),
        if (_closing && state.error != null) ...[
          const SizedBox(height: CoslinkSpace.sm),
          Text(state.error!, style: error),
        ],
        const SizedBox(height: CoslinkSpace.md),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: scheme.error,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CoslinkRadius.control),
            ),
          ),
          onPressed: enabled && _deactivatePassword.text.isNotEmpty
              ? () => _submit(closeAccount: true)
              : null,
          child: const Text('申请注销账号'),
        ),
      ],
    );
  }
}
