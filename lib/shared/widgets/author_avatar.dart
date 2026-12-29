import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';

class AuthorAvatar extends StatelessWidget {
  const AuthorAvatar({super.key, required this.name, this.size = 42});

  final String name;
  final double size;

  static const _palettes = <List<Color>>[
    [Color(0xFF2D5C54), Color(0xFF73AE98)],
    [Color(0xFF47667C), Color(0xFF8CB4CB)],
    [Color(0xFF9A6545), Color(0xFFD9A57F)],
    [Color(0xFF765C85), Color(0xFFB79CC6)],
  ];

  @override
  Widget build(BuildContext context) {
    final hash = name.runes.fold<int>(0, (sum, rune) => sum + rune);
    final palette = _palettes[hash % _palettes.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.first.withAlpha(40),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        initialOf(name),
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
