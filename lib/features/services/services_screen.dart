import 'package:material_ui/material_ui.dart';

import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/state_views.dart';

class ServicesScreen extends StatelessWidget {
  const ServicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 126),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: [
          const PageHeading(
            title: '服务',
            subtitle: '找到合适的创作伙伴',
            trailing: PillTag(
              label: '即将接入',
              background: Color(0xFFFFF2DE),
              foreground: Color(0xFF9A6423),
              icon: Icons.schedule_rounded,
            ),
          ),
          const SizedBox(height: 16),
          const _ServicesHero(),
          const SizedBox(height: 24),
          const Row(
            children: [
              Expanded(
                child: Text(
                  '热门分类',
                  style: TextStyle(
                    color: CoslinkColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Text(
                '3 类创作服务',
                style: TextStyle(color: CoslinkColors.muted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 11),
          _ServiceCategoryCard(
            icon: Icons.brush_rounded,
            title: '妆娘',
            subtitle: '角色妆造 · 活动妆 · 约妆',
            caption: '让角色从细节里走出来',
            tint: const Color(0xFFFBEBEF),
            accent: const Color(0xFFB15E73),
            onTap: () => _showPlaceholder(context, '妆娘'),
          ),
          const SizedBox(height: 11),
          _ServiceCategoryCard(
            icon: Icons.content_cut_rounded,
            title: '毛娘',
            subtitle: '假发造型 · 修剪 · 定型',
            caption: '从发丝到轮廓都更贴合角色',
            tint: const Color(0xFFF8F0E2),
            accent: const Color(0xFF9A7238),
            onTap: () => _showPlaceholder(context, '毛娘'),
          ),
          const SizedBox(height: 11),
          _ServiceCategoryCard(
            icon: Icons.camera_alt_rounded,
            title: '摄影师',
            subtitle: '正片 · 场照 · 外景',
            caption: '用镜头留下属于你的故事',
            tint: const Color(0xFFE9F3F8),
            accent: const Color(0xFF4F7E95),
            onTap: () => _showPlaceholder(context, '摄影师'),
          ),
          const SizedBox(height: 22),
          const _WorkflowCard(),
        ],
      ),
    );
  }

  Future<void> _showPlaceholder(BuildContext context, String name) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.construction_rounded,
          color: CoslinkColors.primary,
          size: 34,
        ),
        title: Text(
          '$name服务',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          '服务市场的列表、详情、预约与订单接口会在后续迭代接入。当前先保留入口和页面结构。',
          style: TextStyle(height: 1.55),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: CoslinkColors.primary,
            ),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }
}

class _ServicesHero extends StatelessWidget {
  const _ServicesHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.fromLTRB(19, 19, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE8F4E3), Color(0xFFF8FBF4)],
        ),
        border: Border.all(color: const Color(0xFFD6E7D2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PillTag(
                  label: 'CREATIVE MARKET',
                  icon: Icons.auto_awesome_rounded,
                  background: Colors.white,
                  foreground: CoslinkColors.primary,
                ),
                const SizedBox(height: 12),
                const Text(
                  '创作服务市场',
                  style: TextStyle(
                    color: CoslinkColors.ink,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  '妆造、造型与摄影服务会在这里集中展示，后续可直接预约与下单。',
                  style: TextStyle(
                    color: CoslinkColors.muted,
                    fontSize: 12.5,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(190),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: CoslinkColors.primary.withAlpha(22),
                  blurRadius: 16,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: CoslinkColors.primary,
              size: 34,
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceCategoryCard extends StatelessWidget {
  const _ServiceCategoryCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.caption,
    required this.tint,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String caption;
  final Color tint;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: CoslinkColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Icon(icon, color: accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: CoslinkColors.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 7),
                        PillTag(
                          label: '待接入',
                          background: tint,
                          foreground: accent,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: CoslinkColors.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      caption,
                      style: const TextStyle(
                        color: CoslinkColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF98A69F)),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkflowCard extends StatelessWidget {
  const _WorkflowCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: CoslinkColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.route_rounded, color: CoslinkColors.primary, size: 20),
              SizedBox(width: 8),
              Text(
                '服务闭环规划',
                style: TextStyle(
                  color: CoslinkColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          const Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              PillTag(label: '01 浏览服务'),
              PillTag(label: '02 预约下单'),
              PillTag(label: '03 交付评价'),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            '当前为 Flutter 最小骨架；下一步会与 PHP 服务模块一一对应，补齐列表、详情、订单和评价。',
            style: TextStyle(
              color: CoslinkColors.muted,
              fontSize: 12,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}
