import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/coslink_theme.dart';

/// 解码 `data:image/...;base64,...` 或原始 base64（头像）为字节。
Uint8List? decodeDataImage(String? source) {
  if (source == null) return null;
  final value = source.trim();
  if (value.isEmpty || value == 'null') return null;
  try {
    if (value.startsWith('data:')) {
      final comma = value.indexOf(',');
      if (comma < 0 || comma == value.length - 1) return null;
      return base64Decode(value.substring(comma + 1));
    }
    return base64Decode(value);
  } on FormatException {
    return null;
  }
}

/// 头像字段返回原始 base64（非 data URL）；统一走 [decodeDataImage] 兼容两种形式。
Uint8List? decodeAvatar(String? source) => decodeDataImage(source);

class RemoteOrDataImage extends StatelessWidget {
  const RemoteOrDataImage({
    super.key,
    required this.source,
    this.height = 190,
    this.borderRadius = CoslinkRadius.mediaAll,
    this.fit = BoxFit.cover,
  });

  final String? source;
  final double height;
  final BorderRadius borderRadius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final value = source?.trim();
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    Widget child;
    final bytes = decodeDataImage(value);
    if (bytes != null) {
      child = Image.memory(
        bytes,
        height: height,
        width: double.infinity,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _ImageFallback(height: height),
      );
    } else if (value.startsWith('http://') || value.startsWith('https://')) {
      child = Image.network(
        value,
        height: height,
        width: double.infinity,
        fit: fit,
        errorBuilder: (_, _, _) => _ImageFallback(height: height),
      );
    } else {
      child = _ImageFallback(height: height);
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: scheme.onSurfaceVariant),
          child: child,
        ),
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: 6),
          Text(
            '图片暂时无法显示',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
