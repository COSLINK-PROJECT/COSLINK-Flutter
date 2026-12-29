import '../../core/auth/auth_repository.dart';
import '../../core/utils/json_utils.dart';

/// 关注接口返回值：最新关注状态与粉丝数。
class FollowResult {
  const FollowResult({required this.following, required this.followersCount});

  final bool following;
  final int followersCount;

  factory FollowResult.fromJson(Map<String, dynamic> json) {
    final count = asInt(json['followers_count']);
    return FollowResult(
      following: asBool(json['following']),
      followersCount: count < 0 ? 0 : count,
    );
  }
}

/// 关注关系仓库：POST /users/{id}/follow 关注、DELETE /users/{id}/follow 取消关注，均幂等。
class FollowRepository {
  FollowRepository(this._auth);

  final AuthRepository _auth;

  Future<FollowResult> follow(int userId) => _change(userId, true);

  Future<FollowResult> unfollow(int userId) => _change(userId, false);

  Future<FollowResult> _change(int userId, bool follow) async {
    if (userId <= 0) {
      throw ArgumentError.value(userId, 'userId', 'user id must be positive');
    }
    final data = await _auth.authorized(
      'users/$userId/follow',
      method: follow ? 'POST' : 'DELETE',
      body: follow ? const <String, dynamic>{} : null,
    );
    return FollowResult.fromJson(data);
  }
}
