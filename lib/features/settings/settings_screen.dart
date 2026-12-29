import 'package:material_ui/material_ui.dart';

import '../../core/state/app_scope.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../auth/auth_form.dart';

/// 设置与账号安全：外观模式、退出其他设备与修改密码。
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _themeLabels = <String>['跟随系统', '浅色', '深色'];

  final TextEditingController _oldController = TextEditingController();
  final TextEditingController _nextController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _submitting = false;

  @override
  void dispose() {
    _oldController.dispose();
    _nextController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _confirmLogoutOthers() async {
    final auth = context.auth;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('退出其他设备？'),
        content: const Text('仅保留当前设备的登录状态。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认退出'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await auth.logoutOthers();
    }
  }

  Future<void> _changePassword() async {
    final auth = context.auth;
    setState(() => _submitting = true);
    await auth.changePassword(_oldController.text, _nextController.text);
    if (!mounted) return;
    // 修改成功时仓库已清除本地会话且无错误；失败导致的掉线仍需内联展示错误。
    if (!auth.state.signedIn && auth.state.error == null) {
      final messenger = ScaffoldMessenger.of(context);
      final navigator = Navigator.of(context);
      navigator.pop();
      messenger.showSnackBar(const SnackBar(content: Text('密码已修改，请重新登录')));
      return;
    }
    setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.auth;
    final state = auth.state;
    final scheme = Theme.of(context).colorScheme;

    if (!state.signedIn) {
      return DetailScaffold(
        title: '设置与账号安全',
        children: _submitting
            ? const [
                SizedBox(height: 80),
                Center(child: CircularProgressIndicator()),
              ]
            : [
                const SizedBox(height: 24),
                Text(
                  state.error ?? '请先登录后管理账号与安全设置。',
                  style: TextStyle(
                    color: state.error != null
                        ? scheme.error
                        : scheme.onSurfaceVariant,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
              ],
      );
    }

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
      children: [
        Text(
          '外观',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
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
        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 16),
        Text(
          state.user?.email ?? '',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: enabled ? _confirmLogoutOthers : null,
            child: const Text('退出其他设备'),
          ),
        ),
        if (state.notice != null) ...[
          const SizedBox(height: 10),
          Text(
            state.notice!,
            style: TextStyle(color: scheme.primary, fontSize: 13),
          ),
        ],
        const SizedBox(height: 22),
        Text(
          '修改密码',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '新密码需 10–72 字节。修改后所有设备均须重新登录。',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: '原密码',
          controller: _oldController,
          enabled: enabled,
          obscureText: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        AppTextField(
          label: '新密码',
          controller: _nextController,
          enabled: enabled,
          obscureText: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        AppTextField(
          label: '确认新密码',
          controller: _confirmController,
          enabled: enabled,
          obscureText: true,
          onChanged: (_) => setState(() {}),
        ),
        if (mismatch) ...[
          const SizedBox(height: 8),
          Text(
            '两次密码不一致',
            style: TextStyle(color: scheme.error, fontSize: 12.5),
          ),
        ],
        if (state.error != null) ...[
          const SizedBox(height: 10),
          Text(
            state.error!,
            style: TextStyle(color: scheme.error, fontSize: 13),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: canChangePassword ? _changePassword : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text('确认修改密码'),
        ),
      ],
    );
  }
}
