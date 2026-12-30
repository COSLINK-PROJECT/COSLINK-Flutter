import 'package:material_ui/material_ui.dart';

import '../../core/theme/coslink_theme.dart';

/// 五角星评分展示，支持半星（向下取半星）。
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.rating, this.size = 16});

  final double? rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final value = rating ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            i <= value
                ? Icons.star_rounded
                : (i - 0.5 <= value
                      ? Icons.star_half_rounded
                      : Icons.star_border_rounded),
            size: size,
            color: CoslinkColors.amber,
          ),
      ],
    );
  }
}

String ratingText(double? average, int count) {
  if (average == null || count == 0) return '暂无评价';
  return '${average.toStringAsFixed(1)} 分 · $count 条评价';
}
