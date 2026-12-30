import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../core/models/community_models.dart';
import '../../../core/theme/coslink_theme.dart';
import '../../../shared/widgets/data_image.dart';

/// 动态媒体区：多图九宫格 + 视频封面/内嵌播放。
///
/// - `detail=false` 用于列表卡片：紧凑网格，点击交给卡片；
/// - `detail=true` 用于详情页：图片可点击全屏查看（双指缩放），视频内嵌播放。
class PostMedia extends StatelessWidget {
  const PostMedia({
    super.key,
    required this.post,
    this.detail = false,
    this.maxHeight = 360,
  });

  final CommunityPost post;
  final bool detail;
  final double maxHeight;

  List<CommunityMedia> get _images =>
      post.media.where((item) => !item.isVideo).toList(growable: false);

  CommunityMedia? get _video {
    for (final item in post.media) {
      if (item.isVideo) return item;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final video = _video;
    if (video != null) {
      return IgnorePointer(
        ignoring: !detail,
        child: _PostVideo(
          key: ValueKey(video.url),
          media: video,
          cover: video.cover ?? post.image,
          detail: detail,
          maxHeight: maxHeight,
        ),
      );
    }
    final images = _images;
    if (images.isEmpty) {
      final legacy = post.image;
      if (legacy == null || legacy.trim().isEmpty) {
        return const SizedBox.shrink();
      }
      return _SingleImage(
        source: legacy,
        detail: detail,
        maxHeight: maxHeight,
        index: 0,
        total: 1,
      );
    }
    if (images.length == 1) {
      return _SingleImage(
        source: images.first.url,
        detail: detail,
        maxHeight: maxHeight,
        index: 0,
        total: 1,
      );
    }
    final columns = images.length == 2 || images.length == 4 ? 2 : 3;
    const gap = CoslinkSpace.xs;
    final rows = <Widget>[];
    for (var start = 0; start < images.length; start += columns) {
      final slice = images.sublist(
        start,
        start + columns > images.length ? images.length : start + columns,
      );
      rows.add(
        Padding(
          padding: EdgeInsets.only(top: start == 0 ? 0 : gap),
          child: Row(
            children: [
              for (var i = 0; i < columns; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                Expanded(
                  child: i < slice.length
                      ? _MediaTile(
                          source: slice[i].url,
                          index: start + i,
                          detail: detail,
                          images: images,
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(CoslinkRadius.media),
      child: Container(
        color: scheme.surfaceContainerLow,
        padding: const EdgeInsets.all(CoslinkSpace.xs),
        child: Column(children: rows),
      ),
    );
  }
}

class _MediaTile extends StatelessWidget {
  const _MediaTile({
    required this.source,
    required this.index,
    required this.detail,
    required this.images,
  });

  final String source;
  final int index;
  final bool detail;
  final List<CommunityMedia> images;

  @override
  Widget build(BuildContext context) {
    final tile = AspectRatio(
      aspectRatio: 1,
      child: RemoteOrDataImage(
        source: source,
        height: double.infinity,
        borderRadius: BorderRadius.circular(CoslinkRadius.control),
      ),
    );
    if (!detail) return tile;
    return GestureDetector(
      onTap: () => _openGallery(context, images, index),
      child: Hero(
        tag: 'community-media-${images[index].id}-$index',
        child: tile,
      ),
    );
  }
}

class _SingleImage extends StatelessWidget {
  const _SingleImage({
    required this.source,
    required this.detail,
    required this.maxHeight,
    required this.index,
    required this.total,
  });

  final String source;
  final bool detail;
  final double maxHeight;
  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    final image = RemoteOrDataImage(
      source: source,
      height: maxHeight,
      borderRadius: BorderRadius.circular(CoslinkRadius.media),
    );
    if (!detail) return image;
    final media = CommunityMedia(
      id: 0,
      type: 'image',
      url: source,
      durationSeconds: null,
      sortOrder: index,
    );
    return GestureDetector(
      onTap: () => _openGallery(context, [media], 0),
      child: image,
    );
  }
}

Future<void> _openGallery(
  BuildContext context,
  List<CommunityMedia> images,
  int initialIndex,
) async {
  if (images.isEmpty) return;
  final controller = PageController(initialPage: initialIndex);
  var page = initialIndex;
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black.withAlpha(220),
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, update) => Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              PageView.builder(
                controller: controller,
                onPageChanged: (index) => update(() => page = index),
                itemCount: images.length,
                itemBuilder: (_, index) => InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: Builder(
                      builder: (context) {
                        final bytes = decodeDataImage(images[index].url);
                        if (bytes != null) {
                          return Image.memory(bytes, fit: BoxFit.contain);
                        }
                        if (images[index].url.startsWith('http')) {
                          return Image.network(
                            images[index].url,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white54,
                              size: 42,
                            ),
                          );
                        }
                        return const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white54,
                          size: 42,
                        );
                      },
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: SafeArea(
                  child: IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withAlpha(120),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
              if (images.length > 1)
                Positioned(
                  bottom: 20,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withAlpha(140),
                          borderRadius: BorderRadius.circular(
                            CoslinkRadius.pill,
                          ),
                        ),
                        child: Text(
                          '${page + 1} / ${images.length} · 左右滑动查看',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 8,
                left: 8,
                child: SafeArea(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withAlpha(120),
                      borderRadius: BorderRadius.circular(
                        CoslinkRadius.control,
                      ),
                    ),
                    child: Text(
                      '${images.length} 张图片',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  controller.dispose();
}

/// 视频媒体：默认显示封面、时长和播放按钮；点击后创建播放器并内嵌播放。
///
/// 播放器初始化失败时保留封面并给出明确提示（例如服务器不可达或格式不支持），
/// 不让视频异常影响整条动态的浏览。
class _PostVideo extends StatefulWidget {
  const _PostVideo({
    super.key,
    required this.media,
    required this.cover,
    required this.detail,
    required this.maxHeight,
  });

  final CommunityMedia media;
  final String? cover;
  final bool detail;
  final double maxHeight;

  @override
  State<_PostVideo> createState() => _PostVideoState();
}

class _PostVideoState extends State<_PostVideo> {
  VideoPlayerController? _controller;
  bool _loading = false;
  bool _failed = false;
  String? _error;
  bool _muted = false;

  @override
  void dispose() {
    final controller = _controller;
    _controller = null;
    controller?.removeListener(_onPlayerTick);
    controller?.dispose();
    super.dispose();
  }

  void _onPlayerTick() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _start() async {
    if (_loading || _controller != null) return;
    final url = widget.media.url.trim();
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      setState(() {
        _failed = true;
        _error = '视频地址无效';
      });
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
      _error = null;
    });
    final controller = VideoPlayerController.networkUrl(
      uri,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    try {
      await controller.initialize().timeout(const Duration(seconds: 15));
      if (!mounted) {
        await controller.dispose();
        return;
      }
      controller.addListener(_onPlayerTick);
      await controller.play();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _loading = false;
      });
    } catch (_) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
        _error = '视频暂时无法播放，请稍后重试';
      });
    }
  }

  Future<void> _toggle() async {
    final controller = _controller;
    if (controller == null) {
      await _start();
      return;
    }
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
    if (mounted) setState(() {});
  }

  void _toggleMute() {
    final controller = _controller;
    if (controller == null) return;
    setState(() {
      _muted = !_muted;
      controller.setVolume(_muted ? 0 : 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final controller = _controller;
    final ratio = controller != null && controller.value.aspectRatio > 0
        ? controller.value.aspectRatio
        : 16 / 9;
    final height = widget.detail
        ? (MediaQuery.sizeOf(context).width - 36) / ratio
        : 210.0;
    final cover = widget.cover;
    return ClipRRect(
      borderRadius: BorderRadius.circular(CoslinkRadius.media),
      child: SizedBox(
        width: double.infinity,
        height: height.clamp(160, widget.maxHeight + 120),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (controller != null)
              FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: controller.value.size.width,
                  height: controller.value.size.height,
                  child: VideoPlayer(controller),
                ),
              )
            else if (cover != null && cover.trim().isNotEmpty)
              RemoteOrDataImage(
                source: cover,
                height: height,
                borderRadius: BorderRadius.zero,
              )
            else
              Container(
                color: CoslinkColors.primaryDeep,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.movie_creation_outlined,
                  color: Colors.white70,
                  size: 42,
                ),
              ),
            if (controller == null)
              Container(color: Colors.black.withAlpha(54)),
            if (controller == null || !controller.value.isPlaying)
              Center(
                child: _loading
                    ? const SizedBox(
                        width: 34,
                        height: 34,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.6,
                          color: Colors.white,
                        ),
                      )
                    : Material(
                        color: Colors.black.withAlpha(120),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: widget.detail ? _toggle : null,
                          child: const Padding(
                            padding: EdgeInsets.all(12),
                            child: Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                        ),
                      ),
              ),
            Positioned(
              left: 10,
              top: 10,
              child: _Badge(
                icon: Icons.videocam_rounded,
                label: _durationLabel(widget.media.durationSeconds),
              ),
            ),
            if (controller != null) ...[
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _PlayerControls(
                  controller: controller,
                  muted: _muted,
                  onToggle: _toggle,
                  onMute: _toggleMute,
                ),
              ),
              if (!widget.detail)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _toggle,
                  ),
                ),
            ],
            if (_failed)
              Positioned(
                left: 10,
                right: 10,
                bottom: controller == null ? 10 : 52,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withAlpha(160),
                    borderRadius: BorderRadius.circular(
                      CoslinkRadius.control,
                    ),
                  ),
                  child: Text(
                    _error ?? '视频暂时无法播放',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            if (scheme.brightness == Brightness.dark)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: scheme.outline),
                    borderRadius: BorderRadius.circular(CoslinkRadius.media),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _durationLabel(int? seconds) {
  if (seconds == null || seconds <= 0) return '视频';
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return '视频 ${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(140),
        borderRadius: BorderRadius.circular(CoslinkRadius.control),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerControls extends StatelessWidget {
  const _PlayerControls({
    required this.controller,
    required this.muted,
    required this.onToggle,
    required this.onMute,
  });

  final VideoPlayerController controller;
  final bool muted;
  final VoidCallback onToggle;
  final VoidCallback onMute;

  @override
  Widget build(BuildContext context) {
    final value = controller.value;
    final duration = value.duration;
    final position = value.position;
    final progress = duration.inMilliseconds <= 0
        ? 0.0
        : (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black.withAlpha(170)],
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: value.isPlaying ? '暂停' : '播放',
            onPressed: onToggle,
            visualDensity: VisualDensity.compact,
            color: Colors.white,
            icon: Icon(
              value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 24,
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                backgroundColor: Colors.white24,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${_clock(position)} / ${_clock(duration)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          IconButton(
            tooltip: muted ? '取消静音' : '静音',
            onPressed: onMute,
            visualDensity: VisualDensity.compact,
            color: Colors.white,
            icon: Icon(
              muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              size: 19,
            ),
          ),
        ],
      ),
    );
  }
}

String _clock(Duration value) {
  final total = value.inSeconds;
  final m = total ~/ 60;
  final s = total % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}
