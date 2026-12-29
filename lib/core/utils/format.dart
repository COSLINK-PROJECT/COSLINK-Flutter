/// 展示层格式化工具，与 Android 端保持一致的文案与时区处理。
library;

String twoDigits(int value) => value.toString().padLeft(2, '0');

/// 把整数分转换为去掉多余零的元金额字符串：12340 -> "123.4"，10000 -> "100"。
String yuan(int fen) {
  final negative = fen < 0;
  final abs = fen.abs();
  final whole = abs ~/ 100;
  final cents = abs % 100;
  String text;
  if (cents == 0) {
    text = '$whole';
  } else if (cents % 10 == 0) {
    text = '$whole.${cents ~/ 10}';
  } else {
    text = '$whole.${twoDigits(cents)}';
  }
  return negative ? '-$text' : text;
}

/// 把「元」输入解析为整数分；非法输入返回 null。允许 0–999999.99、最多两位小数。
int? priceFenFromInput(String input) {
  final text = input.trim();
  if (!RegExp(r'^\d{1,6}(\.\d{1,2})?$').hasMatch(text)) return null;
  final parts = text.split('.');
  final whole = int.parse(parts[0]);
  final cents = parts.length > 1 ? int.parse(parts[1].padRight(2, '0')) : 0;
  return whole * 100 + cents;
}

/// 按 Unicode 码点计数，对齐 PHP `mb_strlen`。
int codePointLength(String text) => text.runes.length;

DateTime? parseInstant(String? input) {
  final text = input?.trim();
  if (text == null || text.isEmpty || text == 'null') return null;
  return DateTime.tryParse(text);
}

const _weekdays = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

String _weekdayLabel(int weekday) => _weekdays[(weekday - 1).clamp(0, 6)];

String _minuteTime(DateTime value) =>
    '${twoDigits(value.hour)}:${twoDigits(value.minute)}';

String _dateWithMinutes(DateTime value) =>
    '${twoDigits(value.month)}-${twoDigits(value.day)} ${_minuteTime(value)}';

String _fullDateTime(DateTime value) =>
    '${value.year}-${twoDigits(value.month)}-${twoDigits(value.day)} ${_minuteTime(value)}';

/// 例如：12月29日 周一 22:30（设备本地时区）。
String formatDateTime(String? iso) {
  final instant = parseInstant(iso);
  if (instant == null) {
    final raw = iso?.trim();
    return (raw == null || raw.isEmpty) ? '—' : raw;
  }
  final local = instant.toLocal();
  return '${twoDigits(local.month)}月${twoDigits(local.day)}日 '
      '${_weekdayLabel(local.weekday)} ${_minuteTime(local)}';
}

/// 同一天显示为 "12月30日 周三 10:00–11:00"，跨天显示完整起止时间。
String formatTimeRange(String? startIso, String? endIso) {
  final start = parseInstant(startIso);
  final end = parseInstant(endIso);
  if (start == null || end == null) {
    return '${formatDateTime(startIso)} – ${formatDateTime(endIso)}';
  }
  final from = start.toLocal();
  final to = end.toLocal();
  final sameDay =
      from.year == to.year && from.month == to.month && from.day == to.day;
  if (!sameDay) {
    return '${formatDateTime(startIso)} – ${formatDateTime(endIso)}';
  }
  return '${twoDigits(from.month)}月${twoDigits(from.day)}日 '
      '${_weekdayLabel(from.weekday)} '
      '${_minuteTime(from)}–${_minuteTime(to)}';
}

DateTime _dayOf(DateTime value) => DateTime(value.year, value.month, value.day);

int _dayGap(DateTime day, DateTime now) =>
    _dayOf(now).difference(_dayOf(day)).inDays;

/// 聊天气泡时间分隔：当天 HH:mm，昨天“昨天 HH:mm”，同年 MM-dd HH:mm，跨年完整日期。
String formatChatTime(String? iso, {DateTime? now}) {
  final instant = parseInstant(iso);
  if (instant == null) return iso?.trim() ?? '';
  final local = instant.toLocal();
  final current = (now ?? DateTime.now()).toLocal();
  final gap = _dayGap(local, current);
  final hm = _minuteTime(local);
  if (gap == 0) return hm;
  if (gap == 1) return '昨天 $hm';
  if (local.year == current.year) return _dateWithMinutes(local);
  return _fullDateTime(local);
}

/// 会话列表时间：当天 HH:mm，昨天“昨天”，同年 MM-dd，跨年 yyyy-MM-dd。
String formatConversationTime(String? iso, {DateTime? now}) {
  final instant = parseInstant(iso);
  if (instant == null) return '';
  final local = instant.toLocal();
  final current = (now ?? DateTime.now()).toLocal();
  final gap = _dayGap(local, current);
  if (gap == 0) return _minuteTime(local);
  if (gap == 1) return '昨天';
  if (local.year == current.year) {
    return '${twoDigits(local.month)}-${twoDigits(local.day)}';
  }
  return '${local.year}-${twoDigits(local.month)}-${twoDigits(local.day)}';
}

/// 动态与评论时间：当天 HH:mm，昨天“昨天 HH:mm”，同年 MM-dd HH:mm，跨年 yyyy-MM-dd HH:mm。
String formatCommunityTime(String? iso, {DateTime? now}) {
  final instant = parseInstant(iso);
  if (instant == null) return '';
  final local = instant.toLocal();
  final current = (now ?? DateTime.now()).toLocal();
  final gap = _dayGap(local, current);
  if (gap == 0) return _minuteTime(local);
  if (gap == 1) return '昨天 ${_minuteTime(local)}';
  if (local.year == current.year) return _dateWithMinutes(local);
  return _fullDateTime(local);
}

String relativeTime(DateTime? value, {DateTime? now}) {
  if (value == null) return '刚刚';

  final current = now ?? DateTime.now();
  final local = value.isUtc ? value.toLocal() : value;
  final diff = current.difference(local);

  if (diff.isNegative || diff.inSeconds < 60) return '刚刚';
  if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
  if (diff.inHours < 24) return '${diff.inHours} 小时前';
  if (diff.inDays < 7) return '${diff.inDays} 天前';

  return '${local.year}-${twoDigits(local.month)}-${twoDigits(local.day)}';
}

String initialOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'C';
  return String.fromCharCode(trimmed.runes.first).toUpperCase();
}

String _isoWithOffset(DateTime local) {
  final offset = local.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final abs = offset.abs();
  final offsetText =
      '$sign${twoDigits(abs.inHours)}:${twoDigits(abs.inMinutes % 60)}';
  return '${local.year.toString().padLeft(4, '0')}-${twoDigits(local.month)}-'
      '${twoDigits(local.day)}T${twoDigits(local.hour)}:${twoDigits(local.minute)}:'
      '${twoDigits(local.second)}$offsetText';
}

/// 把本地日期 / 时间 / 时长转换为带时区偏移的 ISO 8601 起止时间（PHP 档期接口要求）。
({String start, String end})? scheduleIsoRange(
  String date,
  String time,
  int durationMinutes,
) {
  if (durationMinutes < 15 || durationMinutes > 1440) return null;
  final dateMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$')
      .firstMatch(date.trim());
  final timeMatch = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(time.trim());
  if (dateMatch == null || timeMatch == null) return null;
  final year = int.parse(dateMatch.group(1)!);
  final month = int.parse(dateMatch.group(2)!);
  final day = int.parse(dateMatch.group(3)!);
  final hour = int.parse(timeMatch.group(1)!);
  final minute = int.parse(timeMatch.group(2)!);
  if (hour > 23 || minute > 59) return null;
  final start = DateTime(year, month, day, hour, minute);
  if (start.year != year ||
      start.month != month ||
      start.day != day ||
      start.hour != hour ||
      start.minute != minute) {
    return null;
  }
  final end = start.add(Duration(minutes: durationMinutes));
  return (start: _isoWithOffset(start), end: _isoWithOffset(end));
}

/// 漫展活动日期：2027年5月1日 周六（设备本地时区）。
String formatExhibitionDate(String? iso) {
  final instant = parseInstant(iso);
  if (instant == null) return '时间待定';
  final local = instant.toLocal();
  return '${local.year}年${local.month}月${local.day}日 ${_weekdayLabel(local.weekday)}';
}

/// 漫展活动起止时间：同日为「2027年5月1日 周六 10:00–18:00」；
/// 跨日同年省略结束年份；跨年完整展示双方。
String formatExhibitionRange(String? startIso, String? endIso) {
  final start = parseInstant(startIso);
  final end = parseInstant(endIso);
  if (start == null || end == null) {
    return '${formatExhibitionDate(startIso)} – ${formatExhibitionDate(endIso)}';
  }
  final from = start.toLocal();
  final to = end.toLocal();
  final sameDay =
      from.year == to.year && from.month == to.month && from.day == to.day;
  if (sameDay) {
    return '${formatExhibitionDate(startIso)} ${_minuteTime(from)}–${_minuteTime(to)}';
  }
  if (from.year == to.year) {
    return '${formatExhibitionDate(startIso)} ${_minuteTime(from)} – '
        '${to.month}月${to.day}日 ${_weekdayLabel(to.weekday)} ${_minuteTime(to)}';
  }
  return '${formatExhibitionDate(startIso)} ${_minuteTime(from)} – '
      '${formatExhibitionDate(endIso)} ${_minuteTime(to)}';
}

/// 活动所处阶段：upcoming / ongoing / past（按设备本地时间对比）。
String exhibitionPhase(String? startIso, String? endIso, {DateTime? now}) {
  final start = parseInstant(startIso);
  final end = parseInstant(endIso);
  final current = (now ?? DateTime.now()).toUtc();
  if (end != null && end.isBefore(current)) return 'past';
  if (start != null && start.isAfter(current)) return 'upcoming';
  if (start != null && end != null) return 'ongoing';
  if (start != null && start.isAfter(current)) return 'upcoming';
  return 'upcoming';
}

/// 活动阶段中文标签。
String exhibitionPhaseLabel(String phase) {
  switch (phase) {
    case 'ongoing':
      return '进行中';
    case 'past':
      return '已结束';
    case 'upcoming':
      return '即将开始';
    default:
      return phase;
  }
}

/// 两个 ISO 时间之间的分钟数（向下取整，不小于 0）。
int slotMinutes(String? startIso, String? endIso) {
  final start = parseInstant(startIso);
  final end = parseInstant(endIso);
  if (start == null || end == null) return 0;
  final minutes = end.difference(start).inMinutes;
  return minutes < 0 ? 0 : minutes;
}
