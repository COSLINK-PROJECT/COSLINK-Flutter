import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';

class AuthorAvatar extends StatelessWidget {
  const AuthorAvatar({super.key, required this.name, this.size = 42});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 只有回退头像使用首字。保持姓名与明暗主题改变时的对比度。
    final strong = name.runes.fold<int>(0, (sum, rune) => sum + rune).isEven;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: strong ? scheme.primaryContainer : scheme.surfaceContainerHighest,
      ),
      child: Text(
        initialOf(name),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: strong ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
          fontSize: size * .4,
          height: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
