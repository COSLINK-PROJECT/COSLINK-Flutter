import 'package:material_ui/material_ui.dart';

import '../../core/models/product_models.dart';

/// 商品状态徽标：草稿/待审核/已发布/已驳回/已下架，亮暗主题均可读。
class ProductStatusBadge extends StatelessWidget {
  const ProductStatusBadge({super.key, required this.status});
  final String status;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final Color background;
    final Color foreground;
    switch (status) {
      case 'published':
        background = scheme.secondaryContainer;
        foreground = scheme.onSecondaryContainer;
      case 'pending':
        background = const Color(0xFFD99943).withAlpha(36);
        foreground = dark ? const Color(0xFFF0C27E) : const Color(0xFF875714);
      case 'rejected':
        background = scheme.error.withAlpha(28);
        foreground = scheme.error;
      default:
        background = scheme.surfaceContainerHighest;
        foreground = scheme.onSurfaceVariant;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        productStatusLabel(status),
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
