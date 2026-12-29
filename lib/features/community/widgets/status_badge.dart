import 'package:material_ui/material_ui.dart';

import '../../../core/models/community_models.dart';

/// 审核状态徽标（已隐藏 / 已移除等），亮暗主题跟随 `colorScheme.error`。
class CommunityStatusBadge extends StatelessWidget {
  const CommunityStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.error.withAlpha(28),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        communityStatusLabel(status),
        style: TextStyle(
          color: scheme.error,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
