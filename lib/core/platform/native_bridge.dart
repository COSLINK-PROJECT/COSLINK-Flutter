import 'dart:io';

import 'package:flutter/services.dart';

/// Android 宿主（MainActivity.kt 的 `coslink/native` 通道）返回的可读错误。
class NativeBridgeException implements Exception {
  const NativeBridgeException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 原生视频选择器返回的本地缓存副本；只携带元数据，由仓库读取字节上传。
class PickedVideo {
  const PickedVideo({
    required this.path,
    required this.filename,
    required this.sizeBytes,
    this.durationSeconds,
  });
  final String path, filename;
  final int sizeBytes;
  final int? durationSeconds;
  factory PickedVideo.fromMap(Map<Object?, Object?> raw) {
    final path = raw['path']?.toString().trim() ?? '';
    final size = raw['size_bytes'];
    final seconds = raw['duration_seconds'];
    if (path.isEmpty || size is! int || size <= 0) {
      throw const NativeBridgeException('无法读取视频，请重试');
    }
    return PickedVideo(
      path: path,
      filename:
          raw['filename']?.toString() ?? path.split(RegExp(r'[/\\]')).last,
      sizeBytes: size,
      durationSeconds: seconds is num ? seconds.toInt() : null,
    );
  }
  Future<Uint8List> readBytes() => File(path).readAsBytes();
}

/// Flutter 与 Android 原生能力的桥接：Keystore 会话加密存储、系统相册选图、
/// 本地外观偏好。全部能力在缺失实现（测试 / 非 Android 宿主）时安全降级。
class NativeBridge {
  const NativeBridge();

  static const MethodChannel _channel = MethodChannel('coslink/native');

  /// 打开系统图片选择器并返回本地压缩后的 JPEG（≤2MB、最长边 1800）；取消时返回 null。
  Future<Uint8List?> pickImage() async {
    try {
      return await _channel.invokeMethod<Uint8List>('pickImage');
    } on PlatformException catch (error) {
      throw NativeBridgeException(
        (error.message == null || error.message!.isEmpty)
            ? '无法读取照片，请换一张较小的图片'
            : error.message!,
      );
    } on MissingPluginException {
      throw const NativeBridgeException('设备没有可用的图片选择器');
    }
  }

  /// 打开系统视频选择器并复制到应用缓存；取消返回 null，超限与读取失败抛出可读错误。
  Future<PickedVideo?> pickVideo() async {
    try {
      final raw = await _channel.invokeMethod<Object?>('pickVideo');
      if (raw == null) return null;
      if (raw is Map) return PickedVideo.fromMap(raw);
      throw const NativeBridgeException('无法读取视频，请重试');
    } on PlatformException catch (error) {
      throw NativeBridgeException(
        (error.message == null || error.message!.isEmpty)
            ? '无法读取视频，请重试'
            : error.message!,
      );
    } on MissingPluginException {
      throw const NativeBridgeException('设备没有可用的视频选择器');
    }
  }

  /// 读取与 `origin` 绑定的加密会话（JSON 字符串 `{"access","refresh"}`）；失败返回 null。
  Future<String?> readSession(String origin) async {
    try {
      return await _channel.invokeMethod<String>('readSession', {
        'origin': origin,
      });
    } on MissingPluginException {
      return null;
    }
  }

  /// 写入加密会话；Keystore 不可用或写入失败时返回 false（调用方回退为仅内存会话）。
  Future<bool> writeSession({
    required String origin,
    required String access,
    required String refresh,
  }) async {
    try {
      final saved = await _channel.invokeMethod<bool>('writeSession', {
        'origin': origin,
        'access': access,
        'refresh': refresh,
      });
      return saved ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> clearSession() async {
    try {
      await _channel.invokeMethod<void>('clearSession');
    } on MissingPluginException {
      // 忽略：测试环境没有原生宿主。
    } on PlatformException {
      // 忽略：清理失败不阻断登出。
    }
  }

  /// 用系统浏览器 / 地图 App 打开 http(s) 链接；失败或宿主不可用时返回 false。
  Future<bool> openUrl(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('openUrl', {
            'url': uri.toString(),
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<int> getThemeMode() async {
    try {
      return await _channel.invokeMethod<int>('getThemeMode') ?? 0;
    } on MissingPluginException {
      return 0;
    } on PlatformException {
      return 0;
    }
  }

  Future<void> setThemeMode(int mode) async {
    try {
      await _channel.invokeMethod<void>('setThemeMode', {'mode': mode});
    } on MissingPluginException {
      // 忽略：测试环境没有原生宿主。
    } on PlatformException {
      // 忽略：偏好写入失败不影响当前界面。
    }
  }
}
