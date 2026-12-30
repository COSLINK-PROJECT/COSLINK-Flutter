import 'package:material_ui/material_ui.dart';

/// 勋章等级：用于区分视觉徽章色阶与展示优先级。
enum BadgeTier { starter, bronze, silver, gold }

/// 单枚个人勋章及其当前解锁进度与积分奖励。
class ProfileBadge {
  const ProfileBadge({
    required this.id,
    required this.title,
    required this.shortRule,
    required this.description,
    required this.icon,
    required this.tier,
    required this.current,
    required this.target,
    required this.rewardPoints,
  });

  final String id;
  final String title;
  final String shortRule;
  final String description;
  final IconData icon;
  final BadgeTier tier;
  final int current;
  final int target;
  final int rewardPoints;

  bool get unlocked => current >= target;

  double get progress {
    if (target <= 0) return 1;
    final ratio = current / target;
    return ratio.clamp(0.0, 1.0);
  }

  String get progressLabel =>
      '${current > target ? target : current} / $target';

  String get rewardLabel => '+$rewardPoints 积分';
}

/// 勋章与积分计算所需的用户实时指标。
class ProfileBadgeMetrics {
  const ProfileBadgeMetrics({
    this.signedIn = true,
    this.postsCount = 0,
    this.likesReceived = 0,
    this.followersCount = 0,
    this.isCreator = false,
    this.servicesCount = 0,
    this.productsCount = 0,
    this.checkInDays = 0,
    this.checkInPoints = 0,
  });

  final bool signedIn;
  final int postsCount;
  final int likesReceived;
  final int followersCount;
  final bool isCreator;
  final int servicesCount;
  final int productsCount;
  final int checkInDays;
  final int checkInPoints;

  int get marketPanelsCount => servicesCount + productsCount;
}

/// 按规则计算用户的全部勋章及进度；每枚勋章解锁后都会自动累加对应积分奖励。
List<ProfileBadge> evaluateProfileBadges(ProfileBadgeMetrics metrics) {
  final safePosts = metrics.postsCount < 0 ? 0 : metrics.postsCount;
  final safeLikes = metrics.likesReceived < 0 ? 0 : metrics.likesReceived;
  final safeMarket = metrics.marketPanelsCount < 0
      ? 0
      : metrics.marketPanelsCount;
  final safeCheckIns = metrics.checkInDays < 0 ? 0 : metrics.checkInDays;

  return <ProfileBadge>[
    ProfileBadge(
      id: 'newcomer',
      title: '新人勋章',
      shortRule: '新人报到',
      description: '完成注册并登录 COSLINK，正式成为社区一员。',
      icon: Icons.eco_outlined,
      tier: BadgeTier.starter,
      current: metrics.signedIn ? 1 : 0,
      target: 1,
      rewardPoints: 20,
    ),
    ProfileBadge(
      id: 'first_post',
      title: '创作新芽',
      shortRule: '发帖 ≥ 1',
      description: '在社区发布第 1 条动态，开启你的创作记录。',
      icon: Icons.edit_note_rounded,
      tier: BadgeTier.starter,
      current: safePosts,
      target: 1,
      rewardPoints: 30,
    ),
    ProfileBadge(
      id: 'checkin_7',
      title: '坚持签到',
      shortRule: '签到 ≥ 7 天',
      description: '累计每日签到满 7 天，养成社区打卡好习惯。',
      icon: Icons.event_available_outlined,
      tier: BadgeTier.bronze,
      current: safeCheckIns,
      target: 7,
      rewardPoints: 50,
    ),
    ProfileBadge(
      id: 'active_creator',
      title: '活跃创作者',
      shortRule: '发帖 ≥ 10',
      description: '累计在社区发布 10 条动态，持续分享灵感与日常。',
      icon: Icons.local_fire_department_outlined,
      tier: BadgeTier.bronze,
      current: safePosts,
      target: 10,
      rewardPoints: 80,
    ),
    ProfileBadge(
      id: 'creator_lv1',
      title: '一级创作勋章',
      shortRule: '发帖 ≥ 100',
      description: '累计发帖达到 100 条，授予社区一级创作勋章。',
      icon: Icons.workspace_premium_outlined,
      tier: BadgeTier.silver,
      current: safePosts,
      target: 100,
      rewardPoints: 300,
    ),
    ProfileBadge(
      id: 'creator_lv2',
      title: '二级创作勋章',
      shortRule: '发帖 ≥ 300',
      description: '累计发帖达到 300 条，授予社区二级创作勋章。',
      icon: Icons.military_tech_outlined,
      tier: BadgeTier.gold,
      current: safePosts,
      target: 300,
      rewardPoints: 600,
    ),
    ProfileBadge(
      id: 'likes_50',
      title: '人气获赞',
      shortRule: '获赞 ≥ 50',
      description: '发布的动态累计获得 50 次点赞认可。',
      icon: Icons.favorite_border_rounded,
      tier: BadgeTier.bronze,
      current: safeLikes,
      target: 50,
      rewardPoints: 100,
    ),
    ProfileBadge(
      id: 'verified_creator',
      title: '认证创作者',
      shortRule: '身份认证',
      description: '通过 COSLINK 创作者入驻审核，解锁创作者专属标识。',
      icon: Icons.verified_outlined,
      tier: BadgeTier.silver,
      current: metrics.isCreator ? 1 : 0,
      target: 1,
      rewardPoints: 150,
    ),
    ProfileBadge(
      id: 'market_publisher',
      title: '板块主理人',
      shortRule: '发布服务/商品',
      description: '在服务市场或商品市场发布至少 1 个个人板块。',
      icon: Icons.storefront_outlined,
      tier: BadgeTier.bronze,
      current: safeMarket,
      target: 1,
      rewardPoints: 60,
    ),
  ];
}

/// 挑选展示在个人名片上的代表勋章（优先展示最高等级的已解锁勋章）。
ProfileBadge? featuredProfileBadge(List<ProfileBadge> badges) {
  final unlocked = badges.where((b) => b.unlocked).toList(growable: false);
  if (unlocked.isEmpty) return null;
  unlocked.sort((a, b) => b.tier.index.compareTo(a.tier.index));
  return unlocked.first;
}

/// 等级阶梯定义。
class LevelTierSpec {
  const LevelTierSpec({
    required this.level,
    required this.title,
    required this.minPoints,
    required this.nextPoints,
  });

  final int level;
  final String title;
  final int minPoints;
  final int nextPoints;
}

const List<LevelTierSpec> kLevelTiers = <LevelTierSpec>[
  LevelTierSpec(level: 1, title: '初入同好', minPoints: 0, nextPoints: 100),
  LevelTierSpec(level: 2, title: '热心萌新', minPoints: 100, nextPoints: 300),
  LevelTierSpec(level: 3, title: '活跃同好', minPoints: 300, nextPoints: 700),
  LevelTierSpec(level: 4, title: '资深创作者', minPoints: 700, nextPoints: 1500),
  LevelTierSpec(level: 5, title: '社区达人', minPoints: 1500, nextPoints: 3000),
  LevelTierSpec(level: 6, title: '星耀创作者', minPoints: 3000, nextPoints: 6000),
  LevelTierSpec(level: 7, title: '殿堂同好', minPoints: 6000, nextPoints: 10000),
  LevelTierSpec(level: 8, title: 'COSLINK 传奇', minPoints: 10000, nextPoints: 10000),
];

/// 个人成长等级与完整积分构成（每日签到 + 勋章奖励 + 创作互动）。
class ProfileLevel {
  const ProfileLevel({
    required this.level,
    required this.title,
    required this.exp,
    required this.nextExp,
    required this.checkInPoints,
    required this.badgePoints,
    required this.activityPoints,
  });

  final int level;
  final String title;
  final int exp;
  final int nextExp;
  final int checkInPoints;
  final int badgePoints;
  final int activityPoints;

  bool get isMaxLevel => level >= kLevelTiers.last.level;

  int get pointsToNext => isMaxLevel ? 0 : (nextExp - exp).clamp(0, nextExp);

  double get progress =>
      isMaxLevel || nextExp <= 0 ? 1.0 : (exp / nextExp).clamp(0.0, 1.0);

  String get label => 'Lv.$level';
  String get progressText => isMaxLevel ? '$exp 积分 · 满级' : '$exp/$nextExp';
}

ProfileLevel computeProfileLevel(
  ProfileBadgeMetrics metrics,
  List<ProfileBadge> badges,
) {
  final checkInPoints = metrics.checkInPoints < 0 ? 0 : metrics.checkInPoints;
  final badgePoints = badges
      .where((b) => b.unlocked)
      .fold<int>(0, (sum, badge) => sum + badge.rewardPoints);
  final posts = metrics.postsCount < 0 ? 0 : metrics.postsCount;
  final likes = metrics.likesReceived < 0 ? 0 : metrics.likesReceived;
  final panels = metrics.marketPanelsCount < 0 ? 0 : metrics.marketPanelsCount;
  final activityPoints = posts * 5 + likes * 2 + panels * 15;
  final total = checkInPoints + badgePoints + activityPoints;

  for (final tier in kLevelTiers) {
    if (tier.level == kLevelTiers.last.level || total < tier.nextPoints) {
      return ProfileLevel(
        level: tier.level,
        title: tier.title,
        exp: total,
        nextExp: tier.nextPoints,
        checkInPoints: checkInPoints,
        badgePoints: badgePoints,
        activityPoints: activityPoints,
      );
    }
  }
  final last = kLevelTiers.last;
  return ProfileLevel(
    level: last.level,
    title: last.title,
    exp: total,
    nextExp: last.nextPoints,
    checkInPoints: checkInPoints,
    badgePoints: badgePoints,
    activityPoints: activityPoints,
  );
}
