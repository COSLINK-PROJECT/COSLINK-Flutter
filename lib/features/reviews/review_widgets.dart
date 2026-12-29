import 'package:material_ui/material_ui.dart';

export '../services/rating.dart' show RatingStars;

/// 星级主题色：暖金色在亮/暗主题下都清晰可辨。
const goldStar = Color(0xFFE8A317);

const _ratingHints = <int, String>{
  1: '很不满意',
  2: '不太满意',
  3: '一般',
  4: '满意',
  5: '非常满意',
};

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
        const SizedBox(height: 4),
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
