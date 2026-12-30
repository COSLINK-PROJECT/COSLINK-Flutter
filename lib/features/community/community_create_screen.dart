import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/community_models.dart';
import '../../core/platform/native_bridge.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/photo_picker.dart';
import '../auth/auth_form.dart';
import 'community_events.dart';
import 'community_repository.dart';
import 'post_detail_screen.dart';
import 'widgets/creator_picker.dart';
import 'widgets/post_media.dart';

/// 新动态发布后进入详情；编辑仅更新元数据，返回更新后的动态。
class CommunityCreateScreen extends StatefulWidget {
  const CommunityCreateScreen({super.key, this.initialPost});
  final CommunityPost? initialPost;

  @override
  State<CommunityCreateScreen> createState() => _CommunityCreateScreenState();
}

class _CommunityCreateScreenState extends State<CommunityCreateScreen> {
  late CommunityRepository _repo;
  bool _started = false;
  final _body = TextEditingController();
  final _title = TextEditingController();
  final _topicInput = TextEditingController();
  late String _type = widget.initialPost?.postType ?? imagePost;
  late bool _showTitle = _title.text.isNotEmpty;
  late final _topics = <String>{
    ...?widget.initialPost?.topics.map((t) => t.name),
  };
  late List<CommunityCreatorRef> _creators = [...?widget.initialPost?.creators];
  Future<List<CommunityTopicStat>>? _popular;
  String? _topicError;
  final _images = <Uint8List>[];
  ({Uint8List bytes, String name, int? seconds})? _video;
  Uint8List? _cover;
  bool _picking = false;
  bool _busy = false;
  String? _error;
  bool get _editing => widget.initialPost != null;
  bool get _isVideo => _type == videoPost;

  @override
  void initState() {
    super.initState();
    _body.text = widget.initialPost?.body ?? '';
    _title.text = widget.initialPost?.title ?? '';
  }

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
    _body.dispose();
    _title.dispose();
    _topicInput.dispose();
    super.dispose();
  }

  bool _addTopics() {
    try {
      final names = parseCommunityTopics(_topicInput.text);
      if (names.isEmpty) throw ArgumentError('请输入话题名称');
      final merged = validateCommunityTopics([..._topics, ...names]);
      setState(() {
        _topics.addAll(merged);
        _topicInput.clear();
        _topicError = null;
      });
      return true;
    } on ArgumentError catch (error) {
      setState(() => _topicError = error.message.toString());
      return false;
    }
  }

  Future<void> _chooseCreators() async {
    final result = await pickCommunityCreators(context, _repo, _creators);
    if (mounted && result != null) setState(() => _creators = result);
  }

  Future<void> _pickVideo({bool sample = false}) async {
    if (_picking || _busy) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final Uint8List bytes;
      final String name;
      int? seconds;
      if (sample) {
        name = 'sample_video.mp4';
        final data = await rootBundle.load('assets/$name');
        bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } else {
        final picked = await const NativeBridge().pickVideo();
        if (picked == null || !mounted) return;
        if (picked.sizeBytes > maxVideoBytes) {
          throw const NativeBridgeException('视频不能超过 20 MB');
        }
        seconds = picked.durationSeconds;
        if (seconds != null &&
            (seconds < 0 || seconds > maxVideoDurationSeconds)) {
          throw const NativeBridgeException('请选择时长不超过 1 小时的视频');
        }
        name = picked.filename;
        if (!RegExp(
          r'\.(mp4|m4v|mov|qt|webm)$',
          caseSensitive: false,
        ).hasMatch(name)) {
          throw const NativeBridgeException('请选择 MP4、MOV 或 WebM 视频');
        }
        bytes = await picked.readBytes();
      }
      if (bytes.isEmpty || bytes.length > maxVideoBytes) {
        throw const NativeBridgeException('请选择 20 MB 以内的有效视频');
      }
      if (mounted) {
        setState(() => _video = (bytes: bytes, name: name, seconds: seconds));
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is NativeBridgeException
              ? error.message
              : '无法读取视频，请重试',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  bool get _canSubmit =>
      !_busy &&
      !_picking &&
      _body.text.trim().isNotEmpty &&
      (_type != workShowcase || _title.text.trim().isNotEmpty) &&
      (!_isVideo || _editing || _video != null);

  Future<void> _submit() async {
    if (!_canSubmit || !context.auth.state.signedIn) return;
    if (_topicInput.text.trim().isNotEmpty && !_addTopics()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final initial = widget.initialPost;
      if (initial != null) {
        final updated = await _repo.updatePost(
          initial.id,
          postType: _type,
          title: _title.text,
          body: _body.text,
          topics: _topics.toList(),
          creators: _creators,
        );
        if (mounted) Navigator.of(context).pop(updated);
        return;
      }
      // 切换类型可以保留草稿，但图片与视频不能混传。
      final video = _isVideo ? _video : null;
      final created = await _repo.createPost(
        postType: _type,
        title: _title.text,
        body: _body.text,
        topics: _topics.toList(),
        creators: _creators,
        images: _isVideo ? const [] : _images,
        video: video?.bytes,
        videoFilename: video?.name,
        videoDurationSeconds: video?.seconds,
        cover: _isVideo ? _cover : null,
      );
      notifyCommunityContentChanged();
      if (!mounted) return;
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
    final ready = !state.restoring && state.signedIn && state.user != null;
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_busy,
      child: DetailScaffold(
        title: _editing ? '编辑动态' : '发布动态',
        bottomBar: !ready
            ? null
            : SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(
                  CoslinkSpace.base,
                  CoslinkSpace.sm,
                  CoslinkSpace.base,
                  CoslinkSpace.md,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: TextStyle(color: scheme.error, fontSize: 13),
                      ),
                      const SizedBox(height: CoslinkSpace.sm),
                    ],
                    FilledButton(
                      onPressed: _canSubmit ? _submit : null,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: Text(
                        _editing
                            ? (_busy ? '正在保存…' : '保存修改')
                            : (_busy ? '正在发布…' : '发布动态'),
                      ),
                    ),
                  ],
                ),
              ),
        children: [
          if (state.restoring) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: CoslinkSpace.sm),
            Text(
              '正在恢复登录状态…',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
          ] else if (!ready) ...[
            Text(
              _editing ? '登录后即可编辑动态。' : '登录后即可发布图文、视频和作品。',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            const SizedBox(height: CoslinkSpace.md),
            const AuthForm(),
          ] else
            AbsorbPointer(
              absorbing: _busy,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _composer(),
              ),
            ),
        ],
      ),
    );
  }

  void _loadTopics() {
    setState(() {
      _popular = _repo.topics(limit: 8);
    });
  }

  List<Widget> _composer() {
    final scheme = Theme.of(context).colorScheme;
    final sectionTitle = TextStyle(
      color: scheme.onSurface,
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.1,
    );
    final helper = TextStyle(
      color: scheme.onSurfaceVariant,
      fontSize: 12.5,
      height: 1.5,
    );
    final requiredTitle = _type == workShowcase;
    return [
      if (!_editing) ...[
        Text(
          '分享创作与日常',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 26,
            fontWeight: FontWeight.w700,
            height: 1.22,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: CoslinkSpace.sm),
        Text('发布后立即公开，请确认你有权分享这些内容。', style: helper),
        const SizedBox(height: CoslinkSpace.lg),
      ],
      Wrap(
        spacing: CoslinkSpace.sm,
        runSpacing: CoslinkSpace.sm,
        children: [
          for (final type in kCommunityPostTypes)
            if (!_editing || (type == videoPost) == widget.initialPost!.isVideo)
              ChoiceChip(
                label: Text(communityPostTypeLabel(type)),
                selected: _type == type,
                showCheckmark: false,
                onSelected: _picking || (_editing && _isVideo)
                    ? null
                    : (_) => setState(() {
                        _type = type;
                        _error = null;
                      }),
              ),
        ],
      ),
      if (requiredTitle || _showTitle || _title.text.isNotEmpty) ...[
        const SizedBox(height: CoslinkSpace.md),
        TextField(
          key: const Key('community-title'),
          controller: _title,
          enabled: !_busy,
          inputFormatters: [_limit(maxPostTitleLength)],
          onChanged: (_) => setState(() => _error = null),
          decoration: InputDecoration(
            labelText: requiredTitle ? '作品标题（必填）' : '标题（可选）',
            counterText:
                '${communityCodePointLength(_title.text)} / $maxPostTitleLength',
          ),
        ),
      ] else
        Padding(
          padding: const EdgeInsets.only(top: CoslinkSpace.xs),
          child: TextButton.icon(
            onPressed: () => setState(() => _showTitle = true),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.only(right: CoslinkSpace.md),
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('添加标题'),
          ),
        ),
      const SizedBox(height: CoslinkSpace.sm),
      TextField(
        key: const Key('community-body'),
        controller: _body,
        enabled: !_busy,
        minLines: 4,
        maxLines: 10,
        keyboardType: TextInputType.multiline,
        inputFormatters: [_limit(maxPostLength)],
        onChanged: (_) => setState(() => _error = null),
        decoration: InputDecoration(
          labelText: '动态正文',
          hintText: '写下此刻的想法、拍摄故事或作品信息…',
          alignLabelWithHint: true,
          counterText:
              '${communityCodePointLength(_body.text)} / $maxPostLength',
        ),
      ),
      const SizedBox(height: CoslinkSpace.base),
      if (_editing) ...[
        Text('编辑时不能修改图片、视频或封面。', style: helper),
        const SizedBox(height: CoslinkSpace.sm),
        PostMedia(post: widget.initialPost!),
      ] else if (_isVideo) ...[
        Text('视频（必填）', style: sectionTitle),
        const SizedBox(height: CoslinkSpace.xs),
        Text('MP4、MOV 或 WebM，最长 1 小时，最大 20 MB。', style: helper),
        if (_video case final video?)
          Row(
            children: [
              Expanded(
                child: Text(
                  video.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onSurface, fontSize: 13.5),
                ),
              ),
              IconButton(
                tooltip: '移除视频',
                onPressed: _picking
                    ? null
                    : () => setState(() => _video = null),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
        Wrap(
          spacing: CoslinkSpace.sm,
          runSpacing: CoslinkSpace.sm,
          children: [
            FilledButton.tonal(
              onPressed: _picking ? null : _pickVideo,
              child: Text(_picking ? '读取中…' : '选择视频'),
            ),
            if (debugSamplesEnabled)
              TextButton(
                onPressed: _picking ? null : () => _pickVideo(sample: true),
                child: const Text('调试示例视频'),
              ),
          ],
        ),
        const SizedBox(height: CoslinkSpace.base),
        Text('封面（可选）', style: sectionTitle),
        const SizedBox(height: CoslinkSpace.sm),
        if (_cover != null) _preview(_cover!, '移除封面', () => _cover = null),
        PhotoPicker(
          key: const Key('cover'),
          label: '选择封面',
          enabled: !_busy,
          onPicked: (bytes) => setState(() => _cover = bytes),
        ),
      ] else ...[
        Row(
          children: [
            Expanded(child: Text('图片（可选）', style: sectionTitle)),
            Text(
              '${_images.length} / $maxPostImages',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: CoslinkSpace.sm),
        if (_images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: CoslinkSpace.sm),
            child: Wrap(
              spacing: CoslinkSpace.sm,
              runSpacing: CoslinkSpace.sm,
              children: [
                for (final (i, bytes) in _images.indexed)
                  _preview(bytes, '移除图片 ${i + 1}', () => _images.removeAt(i)),
              ],
            ),
          ),
        if (_images.length < maxPostImages)
          PhotoPicker(
            key: const Key('images'),
            label: '选择图片',
            enabled: !_busy,
            onPicked: (bytes) => setState(() => _images.add(bytes)),
          ),
      ],
      const Divider(height: CoslinkSpace.xxl),
      Wrap(
        spacing: CoslinkSpace.sm,
        runSpacing: CoslinkSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final topic in _topics)
            InputChip(
              label: Text('#$topic'),
              onDeleted: () => setState(() => _topics.remove(topic)),
            ),
          if (_popular == null)
            TextButton.icon(
              icon: const Icon(Icons.tag_rounded, size: 18),
              label: const Text('添加话题'),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.only(right: CoslinkSpace.md),
              ),
              onPressed: _loadTopics,
            ),
        ],
      ),
      if (_popular != null) ..._topicEditor(),
      const Divider(height: CoslinkSpace.xxl),
      Wrap(
        spacing: CoslinkSpace.sm,
        runSpacing: CoslinkSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final creator in _creators)
            InputChip(
              label: Text(creator.displayName),
              onDeleted: () => setState(() => _creators.remove(creator)),
            ),
          TextButton.icon(
            onPressed: _chooseCreators,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.only(right: CoslinkSpace.md),
            ),
            icon: const Icon(Icons.person_add_alt_rounded, size: 18),
            label: const Text('关联创作者'),
          ),
        ],
      ),
    ];
  }

  TextInputFormatter _limit(int max) => TextInputFormatter.withFunction(
    (old, next) => communityCodePointLength(next.text) <= max ? next : old,
  );

  Widget _preview(Uint8List bytes, String tooltip, VoidCallback remove) =>
      Stack(
        children: [
          PhotoPreview(
            bytes,
            width: 100,
            height: 100,
            borderRadius: BorderRadius.circular(CoslinkRadius.control),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              tooltip: tooltip,
              icon: const Icon(Icons.close_rounded, size: 18),
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.surface,
                foregroundColor: Theme.of(context).colorScheme.onSurface,
                side: BorderSide(color: Theme.of(context).colorScheme.outline),
                minimumSize: const Size.square(32),
                padding: EdgeInsets.zero,
              ),
              onPressed: () => setState(remove),
            ),
          ),
        ],
      );

  List<Widget> _topicEditor() => [
    TextField(
      key: const Key('community-topic'),
      controller: _topicInput,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _addTopics(),
      onChanged: (_) {
        if (_topicError != null) setState(() => _topicError = null);
      },
      decoration: InputDecoration(
        labelText: '话题（最多 $maxPostTopics 个）',
        hintText: '多个话题用空格或 # 分隔',
        errorText: _topicError,
        suffixIcon: IconButton(
          tooltip: '添加',
          icon: const Icon(Icons.add_rounded),
          onPressed: _addTopics,
        ),
      ),
    ),
    FutureBuilder<List<CommunityTopicStat>>(
      future: _popular,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return TextButton(
            onPressed: _loadTopics,
            child: const Text('重新加载热门话题'),
          );
        }
        if (!snapshot.hasData) return const LinearProgressIndicator();
        return Wrap(
          spacing: 6,
          children: [
            for (final item in snapshot.data!)
              if (!_topics.contains(item.name))
                ActionChip(
                  label: Text('#${item.name}'),
                  onPressed: _topics.length >= maxPostTopics
                      ? null
                      : () => setState(() => _topics.add(item.name)),
                ),
          ],
        );
      },
    ),
  ];
}
