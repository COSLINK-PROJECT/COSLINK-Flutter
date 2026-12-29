String relativeTime(DateTime? value, {DateTime? now}) {
  if (value == null) return '刚刚';

  final current = now ?? DateTime.now();
  final local = value.isUtc ? value.toLocal() : value;
  final diff = current.difference(local);

  if (diff.isNegative || diff.inSeconds < 60) return '刚刚';
  if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
  if (diff.inHours < 24) return '${diff.inHours} 小时前';
  if (diff.inDays < 7) return '${diff.inDays} 天前';

  String two(int number) => number.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

String initialOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'C';
  return String.fromCharCode(trimmed.runes.first).toUpperCase();
}
