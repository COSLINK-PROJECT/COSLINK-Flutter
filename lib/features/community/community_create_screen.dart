import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/community_models.dart';
import '../../core/state/app_scope.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/photo_picker.dart';
import '../auth/auth_form.dart';
import 'community_events.dart';
import 'community_repository.dart';
import 'post_detail_screen.dart';

/// 发布动态：登录后 POST /community/posts。
/// 纯文字发送 JSON；选择图片后发送 multipart（body + 本地压缩的 JPEG，<= 2 MB）。
class CommunityCreateScreen extends StatefulWidget {
  const CommunityCreateScreen({super.key});

  @override
  State<CommunityCreateScreen> createState() => _CommunityCreateScreenState();
}

class _CommunityCreateScreenState extends State<CommunityCreateScreen> {
  final TextEditingController _bodyController = TextEditingController();
  late CommunityRepository _repo;
  bool _started = false;
  String _lastValidBody = '';
  Uint8List? _image;
  bool _busy = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _repo = CommunityRepository(context.auth.repository);
    }
  }

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  void _onBodyChanged(String value) {
    if (communityCodePointLength(value) <= maxPostLength) {
      _lastValidBody = value;
      setState(() {
        _error = null;
      });
      return;
    }
    // 超限不更新：恢复为上一个合法输入（对齐 Android 受控输入框行为）。
    _bodyController.value = TextEditingValue(
      text: _lastValidBody,
      selection: TextSelection.collapsed(offset: _lastValidBody.length),
    );
  }

  Future<void> _submit() async {
    if (_busy) return;
    final state = context.auth.state;
    if (state.restoring || !state.signedIn || state.user == null) return;
    final text = _bodyController.text.trim();
    final length = communityCodePointLength(text);
    if (length < 1 || length > maxPostLength) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final chosen = _image;
      final created = chosen != null
          ? await _repo.createWithImage(_bodyController.text, chosen)
          : await _repo.create(_bodyController.text);
      if (!mounted) return;
      notifyCommunityContentChanged();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              PostDetailScreen(postId: created.id, initialPost: created),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = failureMessage(error);
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    final signedIn = state.signedIn && state.user != null;
    return DetailScaffold(
      title: '发布动态',
      children: [
        if (state.restoring) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(color: scheme.primary),
          const SizedBox(height: 10),
          Text(
            '正在恢复登录状态…',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
          ),
        ] else if (!signedIn) ...[
          Text(
            '登录后即可发布动态，支持文字和一张图片。',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          const AuthForm(),
        ] else
          ..._buildComposer(scheme),
      ],
    );
  }

  List<Widget> _buildComposer(ColorScheme scheme) {
    final body = _bodyController.text;
    final trimmedLength = communityCodePointLength(body.trim());
    final canSubmit =
        !_busy && trimmedLength >= 1 && trimmedLength <= maxPostLength;
    return [
      BrandHeroCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '分享创作与日常',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '动态发布后会立即公开；管理员可隐藏或移除违规内容，你可以在「我的动态」查看状态。',
              style: TextStyle(
                color: Colors.white.withAlpha(190),
                fontSize: 12.5,
                height: 1.55,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _bodyController,
        enabled: !_busy,
        minLines: 5,
        maxLines: 10,
        keyboardType: TextInputType.multiline,
        onChanged: _onBodyChanged,
        decoration: const InputDecoration(
          labelText: '动态正文',
          hintText: '写下此刻的想法、拍摄故事或作品信息…',
          alignLabelWithHint: true,
        ),
      ),
      const SizedBox(height: 6),
      SizedBox(
        width: double.infinity,
        child: Text(
          '${communityCodePointLength(body)} / $maxPostLength',
          textAlign: TextAlign.end,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11.5),
        ),
      ),
      const SizedBox(height: 14),
      Text(
        '图片（可选）',
        style: TextStyle(
          color: scheme.onSurface,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 10),
      if (_image != null) ...[
        PhotoPreview(
          _image!,
          height: 220,
          borderRadius: BorderRadius.circular(18),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                '已选择图片，发布时压缩为 JPEG 上传（最大 2 MB）。',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _image = null;
                      _error = null;
                    }),
              child: const Text('移除'),
            ),
          ],
        ),
      ] else ...[
        PhotoPicker(
          label: '选择图片',
          enabled: !_busy,
          onPicked: (bytes) {
            if (!mounted) return;
            setState(() {
              _image = bytes;
              _error = null;
            });
          },
        ),
        const SizedBox(height: 6),
        Text(
          '支持一张图片，会先在本地压缩为 JPEG 再上传。',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12,
            height: 1.45,
          ),
        ),
      ],
      if (_error != null) ...[
        const SizedBox(height: 12),
        Text(
          _error!,
          style: TextStyle(color: scheme.error, fontSize: 12.5, height: 1.45),
        ),
      ],
      const SizedBox(height: 18),
      FilledButton(
        onPressed: canSubmit ? _submit : null,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(_busy ? '正在发布…' : '发布动态'),
      ),
    ];
  }
}
