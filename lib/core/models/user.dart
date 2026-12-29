import '../utils/json_utils.dart';

/// 当前登录用户资料（`GET /users/profile` 与登录响应中的 `user`）。
class User {
  const User({
    required this.id,
    required this.nickname,
    this.email = '',
    required this.roles,
    this.phone = '',
    this.city = '',
    this.bio = '',
    this.avatar,
  });

  final int id;
  final String nickname;
  final String email;

  /// 手机号；邮箱注册账号为 null 时解析为空串。
  final String phone;

  /// 账号主标识：优先邮箱，其次手机号。
  String get accountLabel => email.trim().isNotEmpty ? email.trim() : phone.trim();
  final List<String> roles;
  final String city;
  final String bio;

  /// 原始 base64 JPEG（不是 data URL）；可能为 null。
  final String? avatar;

  bool get creator => roles.contains('creator');

  factory User.fromJson(Map<String, dynamic> json) {
    final rawRoles = json['roles'];
    final roles = rawRoles is List
        ? rawRoles.map((role) => role.toString()).toList(growable: false)
        : const <String>[];
    return User(
      id: asInt(json['id']),
      nickname: asString(json['nickname'], fallback: 'COSLINK 用户'),
      email: asString(json['email']),
      phone: asString(json['phone']),
      roles: roles,
      city: asString(json['city']),
      bio: asString(json['bio']),
      avatar: asNullableString(json['avatar']),
    );
  }
}
