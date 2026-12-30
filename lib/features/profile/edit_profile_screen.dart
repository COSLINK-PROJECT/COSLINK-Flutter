import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/photo_picker.dart';

/// 编辑资料：头像、昵称、城市与个人简介；保存成功后保留提示并清空本地选图状态。
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();

  Uint8List? _jpeg;
  bool _remove = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final user = context.auth.state.user;
    if (user != null) {
      _nameController.text = user.nickname;
      _cityController.text = user.city;
      _bioController.text = user.bio;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cityController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _onPicked(Uint8List bytes) {
    final auth = context.auth;
    auth.dismissMessage();
    setState(() {
      _jpeg = bytes;
      _remove = false;
    });
  }

  void _onRemoveAvatar() {
    final auth = context.auth;
    auth.dismissMessage();
    setState(() {
      _remove = true;
      _jpeg = null;
    });
  }

  Future<void> _save() async {
    final auth = context.auth;
    await auth.saveProfile(
      name: _nameController.text,
      city: _cityController.text,
      bio: _bioController.text,
      jpeg: _jpeg,
      remove: _remove,
    );
    if (!mounted) return;
    if (auth.state.notice == '资料已保存') {
      setState(() {
        _jpeg = null;
        _remove = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.auth;
    final state = auth.state;
    final scheme = Theme.of(context).colorScheme;
    final enabled = !state.busy;
    final user = state.user;
    final currentAvatar = _remove ? null : decodeAvatar(user?.avatar);
    final preview = _jpeg ?? currentAvatar;
    final name = _nameController.text.trim();

    return DetailScaffold(
      title: '编辑资料',
      children: [
        if (preview != null) ...[
          Center(
            child: PhotoPreview(
              preview,
              height: 96,
              width: 96,
              borderRadius: BorderRadius.circular(48),
            ),
          ),
          const SizedBox(height: CoslinkSpace.base),
        ],
        PhotoPicker(label: '选择头像', enabled: enabled, onPicked: _onPicked),
        if (preview != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: enabled ? _onRemoveAvatar : null,
              child: const Text('移除头像'),
            ),
          ),
        const SizedBox(height: CoslinkSpace.base),
        AppTextField(
          label: '昵称',
          controller: _nameController,
          enabled: enabled,
          maxLength: 60,
          onChanged: (_) {
            auth.dismissMessage();
            setState(() {});
          },
        ),
        const SizedBox(height: CoslinkSpace.md),
        AppTextField(
          label: '所在城市',
          hintText: '填写所在城市，可用于同城服务筛选',
          controller: _cityController,
          enabled: enabled,
          maxLength: 60,
          onChanged: (_) {
            auth.dismissMessage();
          },
        ),
        const SizedBox(height: CoslinkSpace.md),
        AppTextField(
          label: '个人简介',
          controller: _bioController,
          enabled: enabled,
          maxLength: 300,
          maxLines: 3,
          onChanged: (_) {
            auth.dismissMessage();
          },
        ),
        const SizedBox(height: CoslinkSpace.md),
        Text(
          '个人资料不会自动公开到创作者主页。',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12.5,
            height: 1.5,
          ),
        ),
        if (state.error != null) ...[
          const SizedBox(height: CoslinkSpace.md),
          Text(
            state.error!,
            style: TextStyle(color: scheme.error, fontSize: 13, height: 1.45),
          ),
        ],
        if (state.notice != null) ...[
          const SizedBox(height: CoslinkSpace.md),
          Text(
            state.notice!,
            style: TextStyle(color: scheme.primary, fontSize: 13, height: 1.45),
          ),
        ],
        const SizedBox(height: CoslinkSpace.base),
        FilledButton(
          onPressed: enabled && name.isNotEmpty ? _save : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CoslinkRadius.control),
            ),
          ),
          child: Text(enabled ? '保存资料' : '保存中…'),
        ),
      ],
    );
  }
}
