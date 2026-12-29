import 'dart:io' show Platform;

/// 向认证接口上报当前设备信息，供服务端「登录设备管理」展示。
/// 仅作为展示线索，当前会话身份始终由服务端签发的 JWT 会话标识判定。
Map<String, String> deviceHeaders() {
  final os = Platform.operatingSystem.toLowerCase();
  final platform = switch (os) {
    'android' || 'ios' || 'macos' || 'windows' || 'linux' => os,
    _ => 'unknown',
  };
  final label = switch (platform) {
    'android' => 'Android',
    'ios' => 'iOS',
    'macos' => 'macOS',
    'windows' => 'Windows',
    'linux' => 'Linux',
    _ => '设备',
  };
  final version = _shortVersion(Platform.operatingSystemVersion);
  final name = version.isEmpty ? label : '$label $version';
  return {
    'X-Platform': platform,
    'X-Device-Name': name.length > 80 ? name.substring(0, 80) : name,
  };
}

String _shortVersion(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return '';
  // Android 版本串形如 "14 (SDK 34)"，仅保留可读版本号。
  final cut = text.indexOf(RegExp(r'\s|\(|;|,'));
  final value = cut < 0 ? text : text.substring(0, cut);
  return value.length > 24 ? value.substring(0, 24) : value;
}
