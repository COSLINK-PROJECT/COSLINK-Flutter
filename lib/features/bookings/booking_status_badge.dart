import 'package:material_ui/material_ui.dart';

import 'booking_models.dart';

/// 预约状态胶囊：配色与 Android `BookingStatusBadge` 逐项一致。
class BookingStatusBadge extends StatelessWidget {
  const BookingStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (status) {
      'PENDING' => (const Color(0xFFFFF0D6), const Color(0xFF8A5A00)),
      'ACCEPTED' => (const Color(0xFFDDF1E4), const Color(0xFF1F6B43)),
      'IN_PROGRESS' => (const Color(0xFFDCEBFF), const Color(0xFF1D4F91)),
      'COMPLETED' => (const Color(0xFFE6E6F2), const Color(0xFF3F3D74)),
      'DISPUTED' => (const Color(0xFFFFE1DE), const Color(0xFF9B2C23)),
      'REJECTED' ||
      'CANCELLED' => (const Color(0xFFECECEC), const Color(0xFF5B5B5B)),
      _ => (const Color(0xFFECECEC), const Color(0xFF444444)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(50),
      ),
      child: Text(
        bookingStatusLabel(status),
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: foreground),
      ),
    );
  }
}
