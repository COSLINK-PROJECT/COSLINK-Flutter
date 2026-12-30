import 'package:material_ui/material_ui.dart';

import '../../core/theme/coslink_theme.dart';
import 'booking_models.dart';

/// 预约状态胶囊：保留状态语义颜色，以浅底 + 细边界减轻视觉重量。
class BookingStatusBadge extends StatelessWidget {
  const BookingStatusBadge({super.key, required this.status});

  final String status;

  ({Color background, Color foreground, Color border}) _colors(
    ColorScheme scheme,
  ) {
    final dark = scheme.brightness == Brightness.dark;
    Color tint(Color color) => color.withAlpha(dark ? 38 : 22);
    switch (status) {
      case 'PENDING':
        return (
          background: tint(CoslinkColors.amber),
          foreground: dark ? const Color(0xFFD6A45D) : const Color(0xFF855710),
          border: CoslinkColors.amber.withAlpha(dark ? 100 : 70),
        );
      case 'ACCEPTED':
        return (
          background: tint(CoslinkColors.primary),
          foreground: dark
              ? const Color(0xFF9CC9B7)
              : CoslinkColors.primaryDeep,
          border: CoslinkColors.primary.withAlpha(dark ? 100 : 70),
        );
      case 'IN_PROGRESS':
        return (
          background: tint(CoslinkColors.sky),
          foreground: dark ? const Color(0xFF9EC6D7) : const Color(0xFF315C6C),
          border: CoslinkColors.sky.withAlpha(dark ? 100 : 70),
        );
      case 'COMPLETED':
        const completed = Color(0xFF3F3D74);
        return (
          background: tint(completed),
          foreground: dark ? const Color(0xFFC3C2E4) : completed,
          border: completed.withAlpha(dark ? 100 : 60),
        );
      case 'DISPUTED':
        return (
          background: tint(CoslinkColors.danger),
          foreground: scheme.error,
          border: scheme.error.withAlpha(dark ? 100 : 70),
        );
      case 'REJECTED':
      case 'CANCELLED':
        return (
          background: scheme.surfaceContainerHighest,
          foreground: scheme.onSurfaceVariant,
          border: scheme.outline,
        );
      default:
        return (
          background: scheme.surfaceContainerHighest,
          foreground: scheme.onSurfaceVariant,
          border: scheme.outline,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = _colors(scheme);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(CoslinkRadius.pill),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        bookingStatusLabel(status),
        style: theme.textTheme.labelMedium?.copyWith(
          color: colors.foreground,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          height: 1.1,
        ),
      ),
    );
  }
}
