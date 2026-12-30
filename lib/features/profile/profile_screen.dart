import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/models/community_models.dart';
import '../../core/models/product_models.dart';
import '../../core/models/service_models.dart';
import '../../core/models/user.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/author_avatar.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/editorial.dart';
import '../../shared/widgets/photo_picker.dart';
import '../auth/login_screen.dart';
import '../bookings/bookings_screen.dart';
import '../community/blocked_users_screen.dart';
import '../community/community_create_screen.dart';
import '../community/community_events.dart';
import '../community/community_repository.dart';
import '../community/favorites_screen.dart';
import '../community/post_detail_screen.dart';
import '../community/user_profile_screen.dart';
import '../community/widgets/status_badge.dart';
import '../creators/creator_screen.dart';
import '../exhibitions/my_exhibitions_screen.dart';
import '../products/favorite_products_screen.dart';
import '../products/my_products_screen.dart';
import '../products/product_detail_screen.dart';
import '../products/product_edit_screen.dart';
import '../products/product_repository.dart';
import '../services/my_services_screen.dart';
import '../services/service_owner_repository.dart';
import '../settings/settings_screen.dart';
import 'daily_checkin_dialog.dart';
import 'edit_profile_screen.dart';
import 'profile_badges.dart';

/// 「我的」Tab：采用模块化圆角卡片布局，聚合等级进度、动态/获赞/关注/粉丝统计、
/// 勋章条、8 格彩色功能入口、最新动态条，以及「我的卡片」（勋章、我发布的帖子/服务/商品、常用服务）。
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? _loadedKey;
  bool _loadingDashboard = false;
  int _generation = 0;

  CommunityUserStats? _stats;
  List<CommunityPost> _myPosts = const [];
  int _myPostsTotal = 0;
  List<OwnedService> _myServices = const [];
  List<OwnedProduct> _myProducts = const [];

  /// 0 = 帖子，1 = 服务，2 = 商品
  int _publishTab = 0;

  @override
  void initState() {
    super.initState();
    communityContentRevision.addListener(_onContentChanged);
  }

  @override
  void dispose() {
    communityContentRevision.removeListener(_onContentChanged);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.auth.state;
    final user = state.user;
    final key = state.signedIn && user != null
        ? '${user.id}:${user.creator}'
        : '';
    if (key == _loadedKey) return;
    _loadedKey = key;
    if (key.isEmpty) {
      _generation++;
      _stats = null;
      _myPosts = const [];
      _myPostsTotal = 0;
      _myServices = const [];
      _myProducts = const [];
      _loadingDashboard = false;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadDashboard());
    });
  }

  void _onContentChanged() {
    if (!mounted || (_loadedKey?.isEmpty ?? true)) return;
    unawaited(_loadDashboard());
  }

  Future<void> _loadDashboard() async {
    final auth = context.auth;
    final user = auth.state.user;
    if (!auth.state.signedIn || user == null) return;
    final generation = ++_generation;
    if (mounted) setState(() => _loadingDashboard = true);

    final communityRepo = CommunityRepository(auth.repository);
    final productRepo = ProductRepository(auth.repository);
    final serviceRepo = ServiceOwnerRepository(auth.repository);

    CommunityUserStats? stats = _stats;
    List<CommunityPost> posts = _myPosts;
    int postsTotal = _myPostsTotal;
    List<OwnedProduct> products = _myProducts;
    List<OwnedService> services = _myServices;

    await Future.wait([
      () async {
        try {
          final profile = await communityRepo.userProfile(user.id);
          stats = profile.stats;
        } catch (_) {}
      }(),
      () async {
        try {
          final page = await communityRepo.mine(page: 1);
          posts = page.items;
          postsTotal = page.total > page.items.length
              ? page.total
              : page.items.length;
        } catch (_) {}
      }(),
      () async {
        try {
          products = await productRepo.mine();
        } catch (_) {}
      }(),
      () async {
        if (!user.creator) {
          services = const [];
          return;
        }
        try {
          services = await serviceRepo.mine();
        } catch (_) {}
      }(),
    ]);

    if (!mounted || generation != _generation) return;
    setState(() {
      _stats = stats;
      _myPosts = posts;
      _myPostsTotal = postsTotal;
      _myProducts = products;
      _myServices = services;
      _loadingDashboard = false;
    });
  }

  Future<void> _refreshAll() async {
    final auth = context.auth;
    if (!auth.state.signedIn) return;
    await Future.wait([auth.refreshProfile(), _loadDashboard()]);
  }

  Future<void> _open(Widget page, {bool refreshAfter = false}) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted && refreshAfter) {
      unawaited(_loadDashboard());
    }
  }

  int get _effectivePostsCount {
    final statsPosts = _stats?.posts ?? 0;
    return _myPostsTotal > statsPosts ? _myPostsTotal : statsPosts;
  }

  int get _effectiveLikesReceived {
    final statsLikes = _stats?.likesReceived ?? 0;
    final sumLikes = _myPosts.fold<int>(0, (sum, post) => sum + post.likeCount);
    return statsLikes > sumLikes ? statsLikes : sumLikes;
  }

  int get _totalCommentsReceived =>
      _myPosts.fold<int>(0, (sum, post) => sum + post.commentCount);

  void _toggleDayNight() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // 当前深色切浅色(1)，当前浅色切深色(2)。
    unawaited(AppScope.of(context).theme.setMode(isDark ? 1 : 2));
  }

  void _openBadgesWall(List<ProfileBadge> badges) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _BadgesWallSheet(badges: badges),
    );
  }

  Future<void> _openCheckInDialog() async {
    final points = context.points;
    final outcome = await showDailyCheckInDialog(context, points: points);
    if (!mounted || outcome == null || outcome.alreadyCheckedIn) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          '签到成功！+${outcome.earnedPoints} 积分（已连续签到 ${outcome.streakDays} 天）',
        ),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 112),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _openPointsCenter(
    ProfileBadgeMetrics metrics,
    List<ProfileBadge> badges,
  ) {
    showPointsCenterSheet(
      context,
      metrics: metrics,
      badges: badges,
      onOpenBadgesWall: () => _openBadgesWall(badges),
    );
  }

  void _openMoreSheet(User user) {
    final auth = context.auth;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final scheme = Theme.of(sheetContext).colorScheme;
        final city = user.city.trim();
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              CoslinkSpace.base,
              0,
              CoslinkSpace.base,
              CoslinkSpace.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '更多服务与管理',
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: CoslinkSpace.md),
                _SheetMenuTile(
                  icon: Icons.edit_outlined,
                  label: '编辑资料',
                  trailing: city.isEmpty ? '未设置位置' : city,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _open(const EditProfileScreen());
                  },
                ),
                _SheetMenuTile(
                  icon: Icons.account_circle_outlined,
                  label: '我的社区主页',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _open(
                      UserProfileScreen(userId: user.id),
                      refreshAfter: true,
                    );
                  },
                ),
                _SheetMenuTile(
                  icon: Icons.block_rounded,
                  label: '黑名单',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _open(const BlockedUsersScreen());
                  },
                ),
                _SheetMenuTile(
                  icon: Icons.settings_outlined,
                  label: '设置与账号安全',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _open(const SettingsScreen());
                  },
                ),
                _SheetMenuTile(
                  icon: Icons.refresh_rounded,
                  label: '刷新个人资料',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _refreshAll();
                  },
                ),
                Divider(height: 16, color: scheme.outline),
                _SheetMenuTile(
                  icon: Icons.logout_rounded,
                  label: '退出登录',
                  danger: true,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    auth.logout();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    // 未登录时不展示「我的」界面，直接进入独立登录页。
    if (!state.restoring && !state.signedIn) {
      return const LoginScreen(embedded: true);
    }

    final points = context.points;
    final scheme = Theme.of(context).colorScheme;
    final user = state.user;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final metrics = ProfileBadgeMetrics(
      signedIn: state.signedIn && user != null,
      postsCount: _effectivePostsCount,
      likesReceived: _effectiveLikesReceived,
      followersCount: _stats?.followers ?? 0,
      isCreator: user?.creator ?? false,
      servicesCount: _myServices.length,
      productsCount: _myProducts.length,
      checkInDays: points.state.totalCheckInDays,
      checkInPoints: points.state.totalCheckInPoints,
    );
    final badges = evaluateProfileBadges(metrics);
    final level = computeProfileLevel(metrics, badges);
    final unlockedBadges = badges.where((b) => b.unlocked).length;

    final list = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(
            CoslinkSpace.base,
            CoslinkSpace.sm,
            CoslinkSpace.base,
            126,
          ),
          children: [
            // 顶栏工具行：对齐参考图右上角轻量图标风格
            Row(
              children: [
                Expanded(
                  child: Text(
                    '账号与创作足迹',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                if (user != null) ...[
                  IconButton(
                    tooltip: '编辑资料',
                    onPressed: () => _open(const EditProfileScreen()),
                    style: IconButton.styleFrom(
                      foregroundColor: scheme.onSurface,
                      minimumSize: const Size.square(40),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                  IconButton(
                    tooltip: '勋章墙',
                    onPressed: () => _openBadgesWall(badges),
                    style: IconButton.styleFrom(
                      foregroundColor: scheme.onSurface,
                      minimumSize: const Size.square(40),
                    ),
                    icon: Badge(
                      label: Text('$unlockedBadges'),
                      backgroundColor: scheme.primary,
                      textColor: scheme.onPrimary,
                      child: const Icon(
                        Icons.workspace_premium_outlined,
                        size: 21,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '刷新资料',
                    onPressed: state.busy ? null : _refreshAll,
                    style: IconButton.styleFrom(
                      foregroundColor: scheme.onSurface,
                      minimumSize: const Size.square(40),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                  ),
                ],
                IconButton(
                  tooltip: '设置',
                  onPressed: () => _open(const SettingsScreen()),
                  style: IconButton.styleFrom(
                    foregroundColor: scheme.onSurface,
                    minimumSize: const Size.square(40),
                  ),
                  icon: const Icon(Icons.settings_outlined, size: 21),
                ),
              ],
            ),
            const SizedBox(height: CoslinkSpace.xs),
            if (state.restoring)
              const _RestoringCard()
            else if (user == null)
              _LoadingProfileCard(busy: state.busy)
            else
              ..._signedInBody(
                context: context,
                state: state,
                user: user,
                isDark: isDark,
                metrics: metrics,
                level: level,
                badges: badges,
              ),
          ],
        ),
      ),
    );

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: scheme.primary,
        backgroundColor: scheme.surface,
        onRefresh: _refreshAll,
        child: list,
      ),
    );
  }

  List<Widget> _signedInBody({
    required BuildContext context,
    required AccountState state,
    required User user,
    required bool isDark,
    required ProfileBadgeMetrics metrics,
    required ProfileLevel level,
    required List<ProfileBadge> badges,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final points = context.points;
    final busy = state.busy;
    final postsCount = metrics.postsCount;
    final likesCount = metrics.likesReceived;
    final followersCount = metrics.followersCount;
    final followingCount = _stats?.following ?? 0;
    final latestPost = _myPosts.isNotEmpty ? _myPosts.first : null;

    return [
      // 1. 头像 + 昵称 + 等级积分进度条 + 签到/主页入口（参考图顶部个人区）
      _ProfileHeaderRow(
        user: user,
        level: level,
        checkedInToday: points.checkedInToday,
        todayReward: points.todayRewardPoints,
        onEditTap: () => _open(const EditProfileScreen()),
        onLevelTap: () => _openPointsCenter(metrics, badges),
        onCheckInTap: _openCheckInDialog,
        onProfileTap: () =>
            _open(UserProfileScreen(userId: user.id), refreshAfter: true),
      ),
      const SizedBox(height: CoslinkSpace.base),

      // 2. 数据统计卡片（动态 / 获赞 / 关注 / 粉丝）
      _StatsStripCard(
        postsCount: postsCount,
        likesReceived: likesCount,
        followingCount: followingCount,
        followersCount: followersCount,
        onTap: () =>
            _open(UserProfileScreen(userId: user.id), refreshAfter: true),
      ),
      const SizedBox(height: CoslinkSpace.md),

      // 3. 勋章进度通知条（参考图「29个应用待更新」单行条）
      _BadgesBannerBar(
        badges: badges,
        onTap: () => _openBadgesWall(badges),
      ),
      const SizedBox(height: CoslinkSpace.md),

      // 4. 8 格彩色功能入口卡片（参考图 2x4 彩色图标网格）
      _ColorfulQuickGrid(
        enabled: !busy,
        items: [
          _ColorGridItem(
            icon: Icons.calendar_month_rounded,
            color: const Color(0xFF1FA693),
            label: '我的预约',
            onTap: () =>
                _open(const BookingsScreen(initialRole: 'customer')),
          ),
          _ColorGridItem(
            icon: Icons.star_rounded,
            color: const Color(0xFF3A8EE6),
            label: '我的收藏',
            onTap: () => _open(const FavoriteProductsScreen()),
          ),
          _ColorGridItem(
            icon: Icons.bookmark_rounded,
            color: const Color(0xFFE06498),
            label: '社区收藏',
            onTap: () => _open(const FavoritesScreen()),
          ),
          _ColorGridItem(
            key: const Key('profile-theme-toggle'),
            icon: isDark ? Icons.wb_sunny_rounded : Icons.dark_mode_rounded,
            color: const Color(0xFFE89B2D),
            label: isDark ? '日间模式' : '夜间模式',
            onTap: _toggleDayNight,
          ),
          _ColorGridItem(
            icon: Icons.inventory_2_rounded,
            color: const Color(0xFFE0574F),
            label: '我的商品',
            onTap: () =>
                _open(const MyProductsScreen(), refreshAfter: true),
          ),
          _ColorGridItem(
            icon: Icons.confirmation_number_rounded,
            color: const Color(0xFFEA7044),
            label: '我的漫展',
            onTap: () => _open(const MyExhibitionsScreen()),
          ),
          _ColorGridItem(
            icon: Icons.auto_awesome_rounded,
            color: const Color(0xFF4B7FE8),
            label: '创作者中心',
            onTap: () => _open(const CreatorScreen(), refreshAfter: true),
          ),
          _ColorGridItem(
            key: const Key('profile-more-button'),
            icon: Icons.more_horiz_rounded,
            color: const Color(0xFF2AA3A0),
            label: '更多',
            onTap: () => _openMoreSheet(user),
          ),
        ],
      ),
      const SizedBox(height: CoslinkSpace.md),

      // 5. 最新动态 / 获赞单行条（参考图「回答 ... >」条）
      _LatestPostBar(
        post: latestPost,
        likesReceived: likesCount,
        onTap: () {
          if (latestPost == null) {
            _open(const CommunityCreateScreen(), refreshAfter: true);
          } else if (latestPost.isPublished) {
            _open(
              PostDetailScreen(postId: latestPost.id, initialPost: latestPost),
              refreshAfter: true,
            );
          } else {
            _open(
              CommunityCreateScreen(initialPost: latestPost),
              refreshAfter: true,
            );
          }
        },
      ),
      const SizedBox(height: CoslinkSpace.lg),

      // 6. 「我的卡片」分区标题（参考图「我的卡片   卡片管理」）
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '我的卡片',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            TextButton(
              onPressed: () => _openBadgesWall(badges),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                visualDensity: VisualDensity.compact,
                foregroundColor: scheme.onSurfaceVariant,
              ),
              child: const Text('勋章墙', style: TextStyle(fontSize: 13)),
            ),
          ],
        ),
      ),
      const SizedBox(height: CoslinkSpace.sm),

      // 7. 卡片一：我的勋章（参考图「我关注的话题」大图标圆角卡片）
      _BadgesCard(
        key: const Key('profile-badges-card'),
        badges: badges,
        onOpenAll: () => _openBadgesWall(badges),
      ),
      const SizedBox(height: CoslinkSpace.md),

      // 8. 卡片二：我发布的（帖子 / 服务 / 商品板块 + 收到的赞）
      _PublishedCard(
        key: const Key('profile-published-section'),
        tab: _publishTab,
        loading: _loadingDashboard,
        posts: _myPosts,
        postsCount: postsCount,
        likesReceived: likesCount,
        commentsReceived: _totalCommentsReceived,
        services: _myServices,
        products: _myProducts,
        isCreator: user.creator,
        onSelectTab: (next) => setState(() => _publishTab = next),
        onCreatePost: () =>
            _open(const CommunityCreateScreen(), refreshAfter: true),
        onOpenPost: (post) => post.isPublished
            ? _open(
                PostDetailScreen(postId: post.id, initialPost: post),
                refreshAfter: true,
              )
            : _open(
                CommunityCreateScreen(initialPost: post),
                refreshAfter: true,
              ),
        onManageServices: () => _open(
          user.creator ? const MyServicesScreen() : const CreatorScreen(),
          refreshAfter: true,
        ),
        onCreateProduct: () =>
            _open(const ProductEditScreen(), refreshAfter: true),
        onOpenProduct: (product) => _open(
          product.status == 'published'
              ? ProductDetailScreen(productId: product.id)
              : const MyProductsScreen(),
          refreshAfter: true,
        ),
        onOpenAllProducts: () =>
            _open(const MyProductsScreen(), refreshAfter: true),
      ),
      const SizedBox(height: CoslinkSpace.md),

      // 9. 卡片三：我的常去（参考图底部「我的常去」卡片）
      _FrequentCard(
        city: user.city.trim(),
        isCreator: user.creator,
        onEditProfile: () => _open(const EditProfileScreen()),
        onPublishPost: () =>
            _open(const CommunityCreateScreen(), refreshAfter: true),
        onPublishProduct: () =>
            _open(const ProductEditScreen(), refreshAfter: true),
        onManageServices: () => _open(
          user.creator ? const MyServicesScreen() : const CreatorScreen(),
          refreshAfter: true,
        ),
      ),

      if (state.temporary) ...[
        const SizedBox(height: CoslinkSpace.md),
        Text(
          '设备无法安全保存登录信息，本次登录仅在应用运行期间有效。',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12.5,
            height: 1.5,
          ),
        ),
      ],
      if (state.error != null) ...[
        const SizedBox(height: CoslinkSpace.md),
        Text(
          state.error!,
          style: TextStyle(color: scheme.error, fontSize: 13, height: 1.45),
        ),
      ],
    ];
  }
}

/// 顶部个人行：圆形头像 + 昵称 + Lv.X 等级积分进度条 + 签到按钮与主页箭头。
class _ProfileHeaderRow extends StatelessWidget {
  const _ProfileHeaderRow({
    required this.user,
    required this.level,
    required this.checkedInToday,
    required this.todayReward,
    required this.onEditTap,
    required this.onLevelTap,
    required this.onCheckInTap,
    required this.onProfileTap,
  });

  final User user;
  final ProfileLevel level;
  final bool checkedInToday;
  final int todayReward;
  final VoidCallback onEditTap;
  final VoidCallback onLevelTap;
  final VoidCallback onCheckInTap;
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final avatar = decodeAvatar(user.avatar);
    final account = user.accountLabel.trim();
    final city = user.city.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: onEditTap,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.45),
                  width: 1.5,
                ),
              ),
              child: avatar != null
                  ? PhotoPreview(
                      avatar,
                      height: 60,
                      width: 60,
                      borderRadius: BorderRadius.circular(30),
                    )
                  : AuthorAvatar(name: user.nickname, size: 60),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: InkWell(
              key: const Key('profile-level-entry'),
              onTap: onLevelTap,
              borderRadius: BorderRadius.circular(CoslinkRadius.control),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            user.nickname,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        if (city.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          SoftTag(
                            label: city,
                            icon: Icons.location_on_outlined,
                            dense: true,
                          ),
                        ],
                      ],
                    ),
                    if (account.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        account,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ],
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${level.label} ${level.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.primary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          level.progressText,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(CoslinkRadius.pill),
                      child: LinearProgressIndicator(
                        value: level.progress,
                        minHeight: 5,
                        color: scheme.primary,
                        backgroundColor: scheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FilledButton.tonal(
                key: const Key('profile-checkin-button'),
                onPressed: onCheckInTap,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(checkedInToday ? '已签到 ✓' : '签到+$todayReward'),
              ),
              const SizedBox(height: 2),
              InkWell(
                onTap: onProfileTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '主页',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 统计圆角卡片（动态 / 获赞 / 关注 / 粉丝）。
class _StatsStripCard extends StatelessWidget {
  const _StatsStripCard({
    required this.postsCount,
    required this.likesReceived,
    required this.followingCount,
    required this.followersCount,
    required this.onTap,
  });

  final int postsCount;
  final int likesReceived;
  final int followingCount;
  final int followersCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = <({Key? key, String value, String label})>[
      (key: const Key('profile-stat-posts'), value: '$postsCount', label: '动态'),
      (key: const Key('profile-stat-likes'), value: '$likesReceived', label: '获赞'),
      (key: null, value: '$followingCount', label: '关注'),
      (key: null, value: '$followersCount', label: '粉丝'),
    ];
    return PaperPanel(
      padding: const EdgeInsets.symmetric(vertical: 14),
      onTap: onTap,
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              key: item.key,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.value,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.label,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 勋章状态单行条：左侧提示已点亮数量，右侧并排 3 枚徽章小图标 + 箭头。
class _BadgesBannerBar extends StatelessWidget {
  const _BadgesBannerBar({required this.badges, required this.onTap});

  final List<ProfileBadge> badges;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unlocked = badges.where((b) => b.unlocked).toList(growable: false);
    final preview = <ProfileBadge>[
      ...unlocked,
      ...badges.where((b) => !b.unlocked),
    ].take(3).toList(growable: false);

    return PaperPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Text(
              '已点亮 ${unlocked.length} / ${badges.length} 枚创作勋章',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          for (var i = 0; i < preview.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            _MiniBadgeIconBox(badge: preview[i]),
          ],
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            size: 19,
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _MiniBadgeIconBox extends StatelessWidget {
  const _MiniBadgeIconBox({required this.badge});

  final ProfileBadge badge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = _badgeAccent(badge.tier, scheme);
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: badge.unlocked
            ? accent.withValues(alpha: 0.18)
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: badge.unlocked
              ? accent.withValues(alpha: 0.55)
              : scheme.outline,
        ),
      ),
      child: Icon(
        badge.icon,
        size: 15,
        color: badge.unlocked ? accent : scheme.onSurfaceVariant,
      ),
    );
  }
}

class _ColorGridItem {
  const _ColorGridItem({
    this.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  final Key? key;
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
}

/// 2x4 彩色图标网格卡片（对应参考图核心 8 宫格功能区）。
class _ColorfulQuickGrid extends StatelessWidget {
  const _ColorfulQuickGrid({required this.enabled, required this.items});

  final bool enabled;
  final List<_ColorGridItem> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = <List<_ColorGridItem>>[];
    for (var i = 0; i < items.length; i += 4) {
      rows.add(items.sublist(i, i + 4 > items.length ? items.length : i + 4));
    }

    return PaperPanel(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) const SizedBox(height: 6),
            Row(
              children: [
                for (final item in rows[r])
                  Expanded(
                    child: InkWell(
                      key: item.key,
                      onTap: enabled ? item.onTap : null,
                      borderRadius: BorderRadius.circular(
                        CoslinkRadius.control,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 8,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              item.icon,
                              size: 25,
                              color: enabled
                                  ? item.color
                                  : scheme.onSurfaceVariant.withAlpha(110),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                item.label,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  color: enabled
                                      ? scheme.onSurface
                                      : scheme.onSurfaceVariant,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 单行动态/获赞摘要条（参考图「回答 ... >」条）。
class _LatestPostBar extends StatelessWidget {
  const _LatestPostBar({
    required this.post,
    required this.likesReceived,
    required this.onTap,
  });

  final CommunityPost? post;
  final int likesReceived;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tagLabel = post == null ? '创作' : communityPostTypeLabel(post!.postType);
    final headline = post == null
        ? '发一条动态即可点亮「创作新芽」勋章'
        : ((post!.title?.trim().isNotEmpty ?? false)
              ? post!.title!.trim()
              : post!.body.trim());

    return PaperPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              tagLabel,
              style: TextStyle(
                color: scheme.onPrimary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              headline.isEmpty ? '查看我的最新动态' : headline,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '♥ $likesReceived',
            style: TextStyle(
              color: scheme.primary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 2),
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

/// 卡片一：我的勋章（参考图「我关注的话题」大圆角方块图标样式）。
class _BadgesCard extends StatelessWidget {
  const _BadgesCard({super.key, required this.badges, required this.onOpenAll});

  final List<ProfileBadge> badges;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ordered = <ProfileBadge>[
      ...badges.where((b) => b.unlocked),
      ...badges.where((b) => !b.unlocked),
    ];

    return PaperPanel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onOpenAll,
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '我的勋章',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 108,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ordered.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final badge = ordered[index];
                final accent = _badgeAccent(badge.tier, scheme);
                return InkWell(
                  onTap: onOpenAll,
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 78,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: badge.unlocked
                                ? accent
                                : scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(14),
                            border: badge.unlocked
                                ? null
                                : Border.all(color: scheme.outline),
                          ),
                          child: Icon(
                            badge.icon,
                            size: 26,
                            color: badge.unlocked
                                ? Colors.white
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          badge.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 12,
                            fontWeight: badge.unlocked
                                ? FontWeight.w700
                                : FontWeight.w500,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          badge.unlocked
                              ? '已获 +${badge.rewardPoints} 分'
                              : '+${badge.rewardPoints} 分 · ${badge.progressLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: badge.unlocked
                                ? accent
                                : scheme.onSurfaceVariant,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 卡片二：我发布的板块（帖子 / 服务 / 商品 + 帖子下方收到的赞）。
class _PublishedCard extends StatelessWidget {
  const _PublishedCard({
    super.key,
    required this.tab,
    required this.loading,
    required this.posts,
    required this.postsCount,
    required this.likesReceived,
    required this.commentsReceived,
    required this.services,
    required this.products,
    required this.isCreator,
    required this.onSelectTab,
    required this.onCreatePost,
    required this.onOpenPost,
    required this.onManageServices,
    required this.onCreateProduct,
    required this.onOpenProduct,
    required this.onOpenAllProducts,
  });

  final int tab;
  final bool loading;
  final List<CommunityPost> posts;
  final int postsCount;
  final int likesReceived;
  final int commentsReceived;
  final List<OwnedService> services;
  final List<OwnedProduct> products;
  final bool isCreator;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onCreatePost;
  final ValueChanged<CommunityPost> onOpenPost;
  final VoidCallback onManageServices;
  final VoidCallback onCreateProduct;
  final ValueChanged<OwnedProduct> onOpenProduct;
  final VoidCallback onOpenAllProducts;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tabs = <({int id, String label})>[
      (id: 0, label: '帖子 $postsCount'),
      (id: 1, label: '服务 ${services.length}'),
      (id: 2, label: '商品 ${products.length}'),
    ];

    return PaperPanel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '我发布的',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: switch (tab) {
                  0 => onCreatePost,
                  1 => onManageServices,
                  _ => onCreateProduct,
                },
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: Text(
                  switch (tab) {
                    0 => '发帖子',
                    1 => isCreator ? '管理服务' : '入驻发服务',
                    _ => '发商品',
                  },
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: scheme.outline)),
            ),
            child: Row(
              children: [
                for (final item in tabs)
                  Expanded(
                    child: InkWell(
                      onTap: () => onSelectTab(item.id),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              item.label,
                              style: TextStyle(
                                color: tab == item.id
                                    ? scheme.onSurface
                                    : scheme.onSurfaceVariant,
                                fontSize: 13,
                                fontWeight: tab == item.id
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          AnimatedContainer(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : CoslinkMotion.state,
                            curve: CoslinkMotion.settle,
                            width: tab == item.id ? 20 : 0,
                            height: 2,
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(
                                CoslinkRadius.pill,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (loading && posts.isEmpty && services.isEmpty && products.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: LinearProgressIndicator(),
            )
          else if (tab == 0)
            _buildPostsTab(context, scheme)
          else if (tab == 1)
            _buildServicesTab(context, scheme)
          else
            _buildProductsTab(context, scheme),
        ],
      ),
    );
  }

  Widget _buildPostsTab(BuildContext context, ColorScheme scheme) {
    final bodyColor = scheme.brightness == Brightness.dark
        ? CoslinkColors.darkBody
        : CoslinkColors.body;
    if (posts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Text(
              '还没有发过帖子，发布首条动态即可点亮「创作新芽」勋章',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: onCreatePost,
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('去发一条动态'),
            ),
          ],
        ),
      );
    }

    final preview = posts.take(3).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < preview.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _MyPostFrame(
            post: preview[i],
            bodyColor: bodyColor,
            onTap: () => onOpenPost(preview[i]),
          ),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CoslinkRadius.control),
          ),
          child: Row(
            children: [
              Icon(Icons.favorite_rounded, size: 15, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '已收到 $likesReceived 个赞  ·  $commentsReceived 条评论',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (postsCount > preview.length)
                Text(
                  '共 $postsCount 篇',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildServicesTab(BuildContext context, ColorScheme scheme) {
    if (services.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Text(
              isCreator ? '还没有发布服务板块' : '认证创作者后即可发布服务板块',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            FilledButton.tonal(
              onPressed: onManageServices,
              child: Text(isCreator ? '去创建服务' : '前往创作者中心'),
            ),
          ],
        ),
      );
    }

    final preview = services.take(3).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < preview.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          GalleryFrame(
            onTap: onManageServices,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          preview[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        preview[i].quote,
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      SoftTag(label: preview[i].statusLabel, dense: true),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${preview[i].categoryName}  ·  ${preview[i].city}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildProductsTab(BuildContext context, ColorScheme scheme) {
    if (products.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Text(
              '还没有发布商品板块',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            FilledButton.tonal(
              onPressed: onCreateProduct,
              child: const Text('去发布商品'),
            ),
          ],
        ),
      );
    }

    final preview = products.take(3).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < preview.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          GalleryFrame(
            onTap: () => onOpenProduct(preview[i]),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          preview[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatPrice(preview[i].priceFen),
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      SoftTag(
                        label: productStatusLabel(preview[i].status),
                        dense: true,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${preview[i].city.isEmpty ? '不限城市' : preview[i].city}  ·  ${preview[i].favoriteCount} 人收藏',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        if (products.length > preview.length)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onOpenAllProducts,
              child: Text('查看全部 ${products.length} 件商品'),
            ),
          ),
      ],
    );
  }
}

/// 卡片三：我的常去（COSLINK 常用快捷服务块，参考图底部「我的常去」）。
class _FrequentCard extends StatelessWidget {
  const _FrequentCard({
    required this.city,
    required this.isCreator,
    required this.onEditProfile,
    required this.onPublishPost,
    required this.onPublishProduct,
    required this.onManageServices,
  });

  final String city;
  final bool isCreator;
  final VoidCallback onEditProfile;
  final VoidCallback onPublishPost;
  final VoidCallback onPublishProduct;
  final VoidCallback onManageServices;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shortcuts =
        <({IconData icon, Color color, String title, String sub, VoidCallback onTap})>[
          (
            icon: Icons.edit_note_rounded,
            color: const Color(0xFF1FA693),
            title: '发布动态',
            sub: '分享作品',
            onTap: onPublishPost,
          ),
          (
            icon: Icons.design_services_rounded,
            color: const Color(0xFF4B7FE8),
            title: isCreator ? '管理服务' : '入驻创作',
            sub: isCreator ? '档期与接单' : '申请认证',
            onTap: onManageServices,
          ),
          (
            icon: Icons.add_business_rounded,
            color: const Color(0xFFEA7044),
            title: '发布商品',
            sub: '二手与定制',
            onTap: onPublishProduct,
          ),
          (
            icon: Icons.location_on_rounded,
            color: const Color(0xFFE06498),
            title: '位置设置',
            sub: city.isEmpty ? '未设置' : city,
            onTap: onEditProfile,
          ),
        ];

    return PaperPanel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '我的常去',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final item in shortcuts)
                Expanded(
                  child: InkWell(
                    onTap: item.onTap,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 4,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: item.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              item.icon,
                              size: 23,
                              color: item.color,
                            ),
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              item.title,
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MyPostFrame extends StatelessWidget {
  const _MyPostFrame({
    required this.post,
    required this.bodyColor,
    required this.onTap,
  });

  final CommunityPost post;
  final Color bodyColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = post.title?.trim() ?? '';
    final body = post.body.trim();
    final time = formatCommunityTime(post.createdAt?.toIso8601String());
    final cover = post.image?.trim();

    return GalleryFrame(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SoftTag(
                            label: communityPostTypeLabel(post.postType),
                            dense: true,
                          ),
                          if (!post.isPublished) ...[
                            const SizedBox(width: 6),
                            CommunityStatusBadge(status: post.status),
                          ],
                          if (time.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                time,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (title.isNotEmpty) ...[
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                        if (body.isNotEmpty) const SizedBox(height: 3),
                      ],
                      if (body.isNotEmpty)
                        Text(
                          body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: bodyColor,
                            fontSize: 13,
                            height: 1.48,
                          ),
                        ),
                    ],
                  ),
                ),
                if (cover != null && cover.isNotEmpty) ...[
                  const SizedBox(width: CoslinkSpace.sm + 2),
                  SizedBox(
                    width: 62,
                    height: 62,
                    child: RemoteOrDataImage(
                      source: cover,
                      height: 62,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: scheme.outline.withValues(alpha: 0.7),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              children: [
                Icon(
                  Icons.favorite_border_rounded,
                  size: 14,
                  color: scheme.primary,
                ),
                const SizedBox(width: 4),
                Text(
                  '收到 ${post.likeCount} 赞',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  Icons.mode_comment_outlined,
                  size: 13.5,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '${post.commentCount}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  Icons.bookmark_border_rounded,
                  size: 14,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '${post.favoriteCount}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 17,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetMenuTile extends StatelessWidget {
  const _SheetMenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = danger ? scheme.error : scheme.onSurface;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
      leading: Icon(icon, size: 20, color: danger ? scheme.error : scheme.primary),
      title: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailing != null && trailing!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                trailing!,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
              ),
            ),
          Icon(
            Icons.chevron_right_rounded,
            size: 19,
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

Color _badgeAccent(BadgeTier tier, ColorScheme scheme) {
  final isDark = scheme.brightness == Brightness.dark;
  return switch (tier) {
    BadgeTier.starter => const Color(0xFF1FA693),
    BadgeTier.bronze => isDark ? const Color(0xFFE0A458) : const Color(0xFFD68624),
    BadgeTier.silver => isDark ? const Color(0xFF5FA6DF) : const Color(0xFF347CC4),
    BadgeTier.gold => isDark ? const Color(0xFFE8B95B) : const Color(0xFFB88014),
  };
}

/// 完整勋章墙弹窗：展示所有勋章、当前进度条与具体获取条件。
class _BadgesWallSheet extends StatelessWidget {
  const _BadgesWallSheet({required this.badges});

  final List<ProfileBadge> badges;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unlocked = badges.where((b) => b.unlocked).length;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CoslinkSpace.lg,
                0,
                CoslinkSpace.md,
                CoslinkSpace.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'COSLINK 勋章墙',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '已点亮 $unlocked / ${badges.length} 枚勋章，持续创作解锁更高阶徽章',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 21),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(
                  CoslinkSpace.base,
                  CoslinkSpace.md,
                  CoslinkSpace.base,
                  CoslinkSpace.xl,
                ),
                itemCount: badges.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: CoslinkSpace.sm + 2),
                itemBuilder: (context, index) {
                  final badge = badges[index];
                  final accent = _badgeAccent(badge.tier, scheme);
                  return PaperPanel(
                    padding: const EdgeInsets.all(14),
                    color: badge.unlocked
                        ? scheme.surface
                        : scheme.surfaceContainerLow,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: badge.unlocked
                                ? accent
                                : scheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: badge.unlocked
                                ? null
                                : Border.all(color: scheme.outline),
                          ),
                          child: Icon(
                            badge.icon,
                            size: 22,
                            color: badge.unlocked
                                ? Colors.white
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: CoslinkSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      badge.title,
                                      style: TextStyle(
                                        color: scheme.onSurface,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  SoftTag(
                                    label: badge.unlocked
                                        ? '已获得 ${badge.rewardLabel}'
                                        : '${badge.shortRule} · ${badge.rewardLabel}',
                                    foreground: badge.unlocked
                                        ? accent
                                        : scheme.onSurfaceVariant,
                                    background: badge.unlocked
                                        ? accent.withValues(alpha: 0.14)
                                        : scheme.surface,
                                    dense: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                badge.description,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 12.5,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                        CoslinkRadius.pill,
                                      ),
                                      child: LinearProgressIndicator(
                                        value: badge.progress,
                                        minHeight: 5,
                                        color: badge.unlocked
                                            ? accent
                                            : scheme.primary,
                                        backgroundColor: scheme.outline,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    badge.progressLabel,
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RestoringCard extends StatelessWidget {
  const _RestoringCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PaperPanel(
      padding: const EdgeInsets.all(CoslinkSpace.lg),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: CoslinkSpace.md),
          Expanded(
            child: Text(
              '正在恢复登录状态…',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingProfileCard extends StatelessWidget {
  const _LoadingProfileCard({required this.busy});

  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PaperPanel(
      padding: const EdgeInsets.all(CoslinkSpace.lg),
      child: Row(
        children: [
          if (busy)
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: scheme.primary,
              ),
            )
          else
            Icon(Icons.person_outline_rounded, color: scheme.primary, size: 22),
          const SizedBox(width: CoslinkSpace.md),
          Expanded(
            child: Text(
              '正在获取资料…',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
