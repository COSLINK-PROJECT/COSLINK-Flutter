import '../utils/format.dart';
import '../utils/json_utils.dart';

/// 一次登录设备会话（`GET /auth/sessions`）。
class AccountSession {
  const AccountSession({
    required this.id,
    required this.current,
    required this.deviceName,
    required this.platform,
    required this.ip,
    this.createdAt,
    this.lastActiveAt,
    this.expiresAt,
  });

  final String id;
  final bool current;
  final String deviceName;
  final String platform;
  final String ip;
  final String? createdAt;
  final String? lastActiveAt;
  final String? expiresAt;

  bool get isAndroid => platform == 'android';
  bool get isIos => platform == 'ios';

  /// 平台标签；服务端未知平台显示「设备」。
  String get platformLabel => switch (platform) {
    'android' => 'Android',
    'ios' => 'iOS',
    'web' => 'Web',
    'macos' => 'macOS',
    'windows' => 'Windows',
    'linux' => 'Linux',
    _ => '设备',
  };

  String get loginTime => formatDateTime(createdAt);
  String get activeTime => formatDateTime(lastActiveAt);

  factory AccountSession.fromJson(Map<String, dynamic> json) {
    return AccountSession(
      id: asString(json['id']),
      current: json['current'] == true,
      deviceName: asString(json['device_name'], fallback: '未知设备'),
      platform: asString(json['platform']),
      ip: asString(json['ip']),
      createdAt: asNullableString(json['created_at']),
      lastActiveAt: asNullableString(json['last_active_at']),
      expiresAt: asNullableString(json['expires_at']),
    );
  }
}

/// 账号隐私设置：允许其他用户发起新私信、在公开创作者主页展示个人城市。
class AccountPrivacy {
  const AccountPrivacy({required this.allowMessages, required this.showCity});

  final bool allowMessages;
  final bool showCity;

  factory AccountPrivacy.fromJson(Map<String, dynamic> json) {
    return AccountPrivacy(
      allowMessages: json['allow_messages'] != false,
      showCity: json['show_city'] == true,
    );
  }
}
