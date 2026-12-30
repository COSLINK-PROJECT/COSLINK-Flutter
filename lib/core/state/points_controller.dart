import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// 单条签到记录。
class CheckInRecord {
  const CheckInRecord({
    required this.dateKey,
    required this.points,
    required this.streakDay,
  });

  final String dateKey;
  final int points;
  final int streakDay;

  Map<String, dynamic> toJson() => {
    'date': dateKey,
    'points': points,
    'streak': streakDay,
  };

  factory CheckInRecord.fromJson(Map<String, dynamic> json) => CheckInRecord(
    dateKey: json['date']?.toString() ?? '',
    points: (json['points'] as num?)?.toInt() ?? 10,
    streakDay: (json['streak'] as num?)?.toInt() ?? 1,
  );
}

/// 单个账号的签到积分持久化状态。
class CheckInState {
  const CheckInState({
    this.totalCheckInPoints = 0,
    this.totalCheckInDays = 0,
    this.streakDays = 0,
    this.lastCheckInDate,
    this.history = const [],
  });

  final int totalCheckInPoints;
  final int totalCheckInDays;
  final int streakDays;
  final String? lastCheckInDate;
  final List<CheckInRecord> history;

  Map<String, dynamic> toJson() => {
    'total_points': totalCheckInPoints,
    'total_days': totalCheckInDays,
    'streak_days': streakDays,
    'last_date': lastCheckInDate,
    'history': [for (final item in history) item.toJson()],
  };

  factory CheckInState.fromJson(Map<String, dynamic> json) {
    final rawHistory = json['history'];
    final history = <CheckInRecord>[
      if (rawHistory is List)
        for (final item in rawHistory)
          if (item is Map<String, dynamic>) CheckInRecord.fromJson(item),
    ];
    final last = json['last_date']?.toString().trim();
    return CheckInState(
      totalCheckInPoints: (json['total_points'] as num?)?.toInt() ?? 0,
      totalCheckInDays: (json['total_days'] as num?)?.toInt() ?? 0,
      streakDays: (json['streak_days'] as num?)?.toInt() ?? 0,
      lastCheckInDate: (last == null || last.isEmpty) ? null : last,
      history: history,
    );
  }
}

/// 签到结果。
class CheckInOutcome {
  const CheckInOutcome({
    required this.alreadyCheckedIn,
    required this.earnedPoints,
    required this.streakDays,
    required this.dateKey,
  });

  final bool alreadyCheckedIn;
  final int earnedPoints;
  final int streakDays;
  final String dateKey;
}

/// 积分签到存储抽象（测试用内存，真机/APKSim 用本地 JSON 文件）。
abstract interface class PointsStore {
  Future<CheckInState> read(String accountKey);
  Future<void> write(String accountKey, CheckInState state);
}

class MemoryPointsStore implements PointsStore {
  final Map<String, CheckInState> _data = {};

  @override
  Future<CheckInState> read(String accountKey) async =>
      _data[accountKey] ?? const CheckInState();

  @override
  Future<void> write(String accountKey, CheckInState state) async {
    _data[accountKey] = state;
  }
}

/// 纯 Dart 文件持久化：存在应用沙盒临时/缓存目录，支持热重载且无需改动原生宿主。
class FilePointsStore implements PointsStore {
  File _fileFor(String accountKey) {
    final safe = accountKey.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File('${Directory.systemTemp.path}/coslink_points_$safe.json');
  }

  @override
  Future<CheckInState> read(String accountKey) async {
    try {
      final file = _fileFor(accountKey);
      if (!await file.exists()) return const CheckInState();
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map<String, dynamic>) {
        return CheckInState.fromJson(decoded);
      }
    } catch (_) {
      // 文件损坏或不可读时安全回退默认状态。
    }
    return const CheckInState();
  }

  @override
  Future<void> write(String accountKey, CheckInState state) async {
    try {
      final file = _fileFor(accountKey);
      await file.writeAsString(jsonEncode(state.toJson()), flush: true);
    } catch (_) {
      // 忽略写入失败，内存状态仍有效。
    }
  }
}

/// 积分与每日签到控制器。
class PointsController extends ChangeNotifier {
  PointsController({
    PointsStore? store,
    DateTime Function()? clock,
    this.autoPromptCheckIn = false,
  }) : _store = store ?? MemoryPointsStore(),
       _clock = clock ?? DateTime.now;

  static const int baseDailyPoints = 10;

  final PointsStore _store;
  final DateTime Function() _clock;

  /// 是否在应用启动进入主壳后自动弹出每日签到弹窗（正式 App 开启，旧测试默认关闭）。
  final bool autoPromptCheckIn;

  String _accountKey = 'guest';
  CheckInState _state = const CheckInState();
  bool _loaded = false;
  String? _promptedDateKey;

  CheckInState get state => _state;
  bool get loaded => _loaded;
  String get accountKey => _accountKey;

  String get todayKey => formatDateKey(_clock());

  String get yesterdayKey =>
      formatDateKey(_clock().subtract(const Duration(days: 1)));

  bool get checkedInToday => _state.lastCheckInDate == todayKey;

  /// 有效连续签到天数（若昨天和今天都没签，则连签归零）。
  int get effectiveStreakDays {
    final last = _state.lastCheckInDate;
    if (last == null) return 0;
    if (last == todayKey || last == yesterdayKey) return _state.streakDays;
    return 0;
  }

  /// 若今天签到，今天将是 7 天周期中的第几天（1..7）。
  int get nextCycleDay {
    if (checkedInToday) {
      final day = effectiveStreakDays % 7;
      return day == 0 ? 7 : day;
    }
    return (effectiveStreakDays % 7) + 1;
  }

  /// 指定周期天数（1..7）可获得的积分：基础 10 分，第 3 天 +5，第 7 天 +20。
  static int pointsForCycleDay(int day) {
    if (day == 7) return baseDailyPoints + 20;
    if (day == 3) return baseDailyPoints + 5;
    return baseDailyPoints;
  }

  int get todayRewardPoints => pointsForCycleDay(nextCycleDay);

  /// 今天是否需要自动弹出启动签到弹窗。
  bool get shouldShowStartupPrompt =>
      autoPromptCheckIn &&
      _loaded &&
      !checkedInToday &&
      _promptedDateKey != todayKey;

  void markStartupPromptHandled() {
    _promptedDateKey = todayKey;
  }

  static String formatDateKey(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> bindAccount(int? userId) async {
    final nextKey = userId == null ? 'guest' : 'user_$userId';
    if (_loaded && nextKey == _accountKey) return;
    _accountKey = nextKey;
    _loaded = false;
    final saved = await _store.read(nextKey);
    if (nextKey != _accountKey) return;
    _state = saved;
    _loaded = true;
    notifyListeners();
  }

  /// 执行今日签到，幂等防重（同一自然日只加一次分）。
  Future<CheckInOutcome> checkInToday() async {
    if (!_loaded) {
      await bindAccount(null);
    }
    final today = todayKey;
    if (_state.lastCheckInDate == today) {
      return CheckInOutcome(
        alreadyCheckedIn: true,
        earnedPoints: 0,
        streakDays: _state.streakDays,
        dateKey: today,
      );
    }
    final continues = _state.lastCheckInDate == yesterdayKey;
    final newStreak = continues ? _state.streakDays + 1 : 1;
    final cycleDay = ((newStreak - 1) % 7) + 1;
    final reward = pointsForCycleDay(cycleDay);

    final record = CheckInRecord(
      dateKey: today,
      points: reward,
      streakDay: newStreak,
    );
    final updated = CheckInState(
      totalCheckInPoints: _state.totalCheckInPoints + reward,
      totalCheckInDays: _state.totalCheckInDays + 1,
      streakDays: newStreak,
      lastCheckInDate: today,
      history: [record, ..._state.history.take(29)],
    );
    _state = updated;
    _promptedDateKey = today;
    notifyListeners();
    await _store.write(_accountKey, updated);
    return CheckInOutcome(
      alreadyCheckedIn: false,
      earnedPoints: reward,
      streakDays: newStreak,
      dateKey: today,
    );
  }
}
