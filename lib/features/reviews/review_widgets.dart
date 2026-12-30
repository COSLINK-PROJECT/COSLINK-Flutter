import 'package:material_ui/material_ui.dart';

import '../../core/theme/coslink_theme.dart';

export '../services/rating.dart' show RatingStars;

/// 星级主题色：纸墨青里的暖琥珀，只作为评分语义色出现。
const goldStar = CoslinkColors.amber;

const _ratingHints = <int, String>{
  1: '很不满意',
  2: '不太满意',
  3: '一般',
  4: '满意',
  5: '非常满意',
};

/// 评价详情专用的星级展示：使用本地主题的暖琥珀与退灰空星。
class ReviewRatingStars extends StatelessWidget {
  const ReviewRatingStars({super.key, required this.rating, this.size = 16});

  final double? rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
            color: i <= value || i - 0.5 <= value
                ? goldStar
                : scheme.onSurfaceVariant.withAlpha(110),
          ),
      ],
    );
  }
}

/// 可点击的 1–5 星评分选择器（评价表单用）。
class RatingInput extends StatelessWidget {
  const RatingInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.size = 36,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final bool enabled;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = value.clamp(0, 5);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            for (var star = 1; star <= 5; star++)
              Semantics(
                button: true,
                selected: star == selected,
                label: '$star 星',
                child: InkResponse(
                  key: ValueKey<String>('rating-star-$star'),
                  onTap: enabled ? () => onChanged(star) : null,
                  radius: size * 0.72,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: Icon(
                      star <= selected
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      size: size,
                      color: star <= selected
                          ? goldStar
                          : scheme.onSurfaceVariant.withAlpha(110),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: CoslinkSpace.xs),
        Text(
          selected == 0
              ? '点击星星评分'
              : '${_ratingHints[selected] ?? ''}（$selected 星）',
          style: TextStyle(
            color: selected == 0 ? scheme.onSurfaceVariant : goldStar,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
