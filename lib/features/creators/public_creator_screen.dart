import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/creator_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/json_utils.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../services/rating.dart';
import '../auth/auth_form.dart';
import '../messages/chat_screen.dart';
import '../messages/message_repository.dart';
import '../services/service_detail_screen.dart';
import 'follow_repository.dart';

/// 公开创作者主页：墨青页头、服务、关于我与 TA 的服务，对齐 Android `PublicCreatorScreen`。
class PublicCreatorScreen extends StatefulWidget {
  const PublicCreatorScreen({super.key, required this.creatorId});

  final int creatorId;

  @override
  State<PublicCreatorScreen> createState() => _PublicCreatorScreenState();
}

class _PublicCreatorScreenState extends State<PublicCreatorScreen> {
  Creator? _creator;
  List<_PublicServiceItem> _services = const [];
  bool _loading = true;
  String? _error;

  bool _started = false;
  String? _authKey;
  bool _authPrompt = false;

  /// 关注/私信目标用户（`creator_user_id`）与关注态；未登录访问时后端返回默认值。
  int _creatorUserId = 0;
  int _followersCount = 0;
  bool _followedByMe = false;
  bool _followBusy = false;
  bool _messageBusy = false;
  String? _notice;
  String? _actionError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.auth.state;
    final key = '${state.signedIn}:${state.user?.id}';
    if (!_started) {
      _started = true;
      _authKey = key;
      // 首帧后再读 AppScope，避免在 initState 内调用 dependOnInheritedWidgetOfExactType。
      WidgetsBinding.instance.addPostFrameCallback((_) => _fetch());
      return;
    }
    if (_authKey == key) return;
    _authKey = key;
    if (state.signedIn) {
      _authPrompt = false;
      _notice = null;
      _actionError = null;
    }
    if (!state.restoring) {
      // 登录态变化后重新拉取主页，刷新 followed_by_me / 粉丝数。
      _fetch();
    }
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    try {
      // 可选登录：未登录匿名读取；已登录带令牌以返回 followed_by_me。
      final data = await context.auth.repository.optional(
        'creators/${widget.creatorId}',
      );
      final creator = Creator.fromJson(data);
      final services = asJsonList(data['services'])
          .map(_PublicServiceItem.fromJson)
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _creator = creator;
        _services = services;
        _creatorUserId = asPositiveIntOrNull(data['creator_user_id']) ?? 0;
        _followersCount = asPositiveIntOrNull(data['followers_count']) ?? 0;
        _followedByMe = asBool(data['followed_by_me']);
        _loading = false;
        _error = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.status == 404 ? '该主页不存在或已下线' : failureMessage(error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = failureMessage(error);
      });
    }
  }

  bool _requireAuth(String prompt) {
    final state = context.auth.state;
    if (state.signedIn && state.user != null) return true;
    setState(() {
      _actionError = null;
      _notice = prompt;
      _authPrompt = true;
    });
    return false;
  }

  Future<void> _toggleFollow() async {
    if (_followBusy || _creatorUserId <= 0) return;
    if (!_requireAuth('登录后才能关注创作者')) return;
    final wasFollowing = _followedByMe;
    setState(() {
      _followBusy = true;
      _notice = null;
      _actionError = null;
    });
    try {
      final repo = FollowRepository(context.auth.repository);
      final result = wasFollowing
          ? await repo.unfollow(_creatorUserId)
          : await repo.follow(_creatorUserId);
      if (!mounted) return;
      setState(() {
        _followedByMe = result.following;
        _followersCount = result.followersCount;
        _followBusy = false;
        _notice = result.following ? '已关注，对方会收到关注通知' : '已取消关注';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _followBusy = false;
        _actionError = failureMessage(error);
      });
    }
  }

  Future<void> _messageCreator() async {
    if (_messageBusy || _creatorUserId <= 0) return;
    if (!_requireAuth('登录后才能给创作者发私信')) return;
    setState(() {
      _messageBusy = true;
      _notice = null;
      _actionError = null;
    });
    try {
      final repo = MessageRepository(context.auth.repository);
      final conversation = await repo.create(_creatorUserId);
      if (!mounted) return;
      setState(() => _messageBusy = false);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen(conversationId: conversation.id),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messageBusy = false;
        _actionError = failureMessage(error);
      });
    }
  }

  void _retry() {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    _fetch();
  }

  void _openService(int serviceId) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ServiceDetailScreen(serviceId: serviceId),
      ),
    );
  }

  Widget _buildActions(ColorScheme scheme) {
    final myId = context.auth.state.user?.id;
    final isSelf = myId != null && myId == _creatorUserId;
    final noticeStyle = TextStyle(
      color: scheme.onSurfaceVariant,
      fontSize: 12.5,
      height: 1.45,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(CoslinkSpace.base),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: CoslinkRadius.cardAll,
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isSelf)
            Text('这是你的公开主页，其他用户可在这里关注你或给你发私信。', style: noticeStyle)
          else
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: _followBusy ? null : _toggleFollow,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      shape: const RoundedRectangleBorder(
                        borderRadius: CoslinkRadius.controlAll,
                      ),
                    ),
                    child: Text(
                      _followBusy ? '处理中…' : (_followedByMe ? '已关注' : '+ 关注'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _messageBusy ? null : _messageCreator,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      shape: const RoundedRectangleBorder(
                        borderRadius: CoslinkRadius.controlAll,
                      ),
                    ),
                    child: Text(_messageBusy ? '正在打开…' : '私信 TA'),
                  ),
                ),
              ],
            ),
          if (!isSelf && (_followersCount > 0 || _followedByMe)) ...[
            const SizedBox(height: 8),
            Text(
              '$_followersCount 人关注${_followedByMe ? ' · 你已关注' : ''}',
              style: noticeStyle,
            ),
          ],
          if (_notice != null) ...[
            const SizedBox(height: 8),
            Text(
              _notice!,
              style: TextStyle(
                color: scheme.primary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ],
          if (_actionError != null) ...[
            const SizedBox(height: 8),
            Text(
              _actionError!,
              style: TextStyle(
                color: scheme.error,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ],
          if (_authPrompt) ...[const SizedBox(height: 12), const AuthForm()],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final creator = _creator;
    final children = <Widget>[];

    if (_error != null) {
      children.add(
        Container(
          padding: const EdgeInsets.all(CoslinkSpace.lg),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: CoslinkRadius.cardAll,
            border: Border.all(color: scheme.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _error!,
                style: TextStyle(
                  color: scheme.error,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _retry, child: const Text('重试')),
            ],
          ),
        ),
      );
    } else if (_loading || creator == null) {
      children.add(const LinearProgressIndicator());
    } else {
      final dark = Theme.of(context).brightness == Brightness.dark;
      final heroForeground = dark
          ? CoslinkColors.darkInk
          : CoslinkColors.onAccent;
      final heroSecondary = heroForeground.withAlpha(198);
      children.add(
        BrandHeroCard(
          padding: const EdgeInsets.all(CoslinkSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: heroSecondary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '已认证  ·  ${creator.role}',
                    style: TextStyle(
                      color: heroSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CoslinkSpace.md),
              Text(
                creator.name,
                style: TextStyle(
                  color: heroForeground,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  height: 1.16,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: CoslinkSpace.md),
              Text(
                '服务城市 · ${creator.city}',
                style: TextStyle(
                  color: heroSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              if (creator.personalCity.trim().isNotEmpty) ...[
                const SizedBox(height: CoslinkSpace.xs),
                Text(
                  '所在城市 · ${creator.personalCity}',
                  style: TextStyle(
                    color: heroSecondary,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: CoslinkSpace.md),
              Row(
                children: [
                  RatingStars(rating: creator.ratingAverage, size: 15),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      ratingText(creator.ratingAverage, creator.reviewCount),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: heroSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      if (_creatorUserId > 0) {
        children.add(const SizedBox(height: CoslinkSpace.md));
        children.add(_buildActions(scheme));
      }
      children.add(const SizedBox(height: CoslinkSpace.lg));
      children.add(
        Text(
          creator.title.trim().isNotEmpty ? creator.title : creator.role,
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            height: 1.3,
            letterSpacing: -0.3,
          ),
        ),
      );
      children.add(const SizedBox(height: CoslinkSpace.sm));
      children.add(
        Text(
          creator.quote,
          style: TextStyle(
            color: scheme.primary,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      children.add(const SizedBox(height: CoslinkSpace.lg));
      children.add(Divider(height: 1, color: scheme.outline));
      children.add(const SizedBox(height: CoslinkSpace.base));
      children.add(
        Text(
          '关于我',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      );
      children.add(const SizedBox(height: CoslinkSpace.sm));
      children.add(
        Text(
          creator.bio.trim().isEmpty ? '这位创作者还没有填写介绍。' : creator.bio,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 13.5,
            height: 1.65,
          ),
        ),
      );
      if (_services.isNotEmpty) {
        children.add(const SizedBox(height: CoslinkSpace.lg));
        children.add(Divider(height: 1, color: scheme.outline));
        children.add(const SizedBox(height: CoslinkSpace.base));
        children.add(
          Text(
            'TA 的服务',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
            ),
          ),
        );
        children.add(const SizedBox(height: CoslinkSpace.xs));
        for (var index = 0; index < _services.length; index++) {
          if (index > 0) {
            children.add(Divider(height: 1, color: scheme.outline));
          }
          children.add(
            _PublicServiceTile(
              item: _services[index],
              onTap: () => _openService(_services[index].id),
            ),
          );
        }
      }
    }

    return DetailScaffold(title: '创作者主页', children: children);
  }
}

/// 公开主页返回的已发布服务摘要（`services[]` 条目）。
class _PublicServiceItem {
  const _PublicServiceItem({
    required this.id,
    required this.title,
    required this.priceFen,
    required this.hasCover,
  });

  final int id;
  final String title;
  final int priceFen;
  final bool hasCover;

  factory _PublicServiceItem.fromJson(Map<String, dynamic> json) {
    return _PublicServiceItem(
      id: asInt(json['id']),
      title: asString(json['title']),
      priceFen: asInt(json['price_fen']),
      hasCover: asBool(json['has_cover']),
    );
  }
}

class _PublicServiceTile extends StatelessWidget {
  const _PublicServiceTile({required this.item, required this.onTap});

  final _PublicServiceItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = item.title.trim().isEmpty ? '未命名服务' : item.title;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CoslinkRadius.small),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CoslinkSpace.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: CoslinkSpace.xs),
                  Text(
                    '¥${yuan(item.priceFen)} 起',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
