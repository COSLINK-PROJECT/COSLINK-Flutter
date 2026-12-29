import '../utils/format.dart';
import '../utils/json_utils.dart';

/// 漫展活动字段上限（与 PHP 校验一致，按 Unicode 码点计数）。
const int maxExhibitionTitleLength = 180;
const int maxExhibitionDescriptionLength = 2000;
const int maxExhibitionVenueLength = 180;
const int maxExhibitionAddressLength = 500;
const int maxExhibitionOrganizerLength = 120;
const int maxExhibitionUrlLength = 500;

/// 时间筛选：key 为接口 `time` 参数，value 为界面标签。
const Map<String, String> exhibitionTimeFilters = <String, String>{
  'upcoming': '近期',
  'ongoing': '进行中',
  'past': '已结束',
  'all': '全部',
};

/// 来源标签：官方 / 用户提交。用户提交即使审核通过也绝不显示为官方。
String exhibitionSourceLabel(String sourceType) =>
    sourceType == 'official' ? '平台官方' : '用户提交';

String exhibitionStateLabel(String state) {
  switch (state) {
    case 'approved':
      return '已通过';
    case 'rejected':
      return '已驳回';
    case 'offline':
      return '已下架';
    case 'pending':
      return '待审核';
    default:
      return state;
  }
}

String exhibitionReviewLabel(String reviewStatus) {
  switch (reviewStatus) {
    case 'approved':
      return '已通过';
    case 'rejected':
      return '已驳回';
    case 'pending':
      return '待审核';
    default:
      return reviewStatus;
  }
}

/// 城市项（`GET /exhibitions/cities`）。
class ExhibitionCity {
  const ExhibitionCity({
    required this.code,
    required this.name,
    required this.count,
  });

  final String code;
  final String name;
  final int count;

  factory ExhibitionCity.fromJson(Map<String, dynamic> json) {
    final code = asString(json['code']).trim();
    return ExhibitionCity(
      code: code,
      name: asString(json['name'], fallback: code).trim(),
      count: asInt(json['count']),
    );
  }
}

class ExhibitionOrganizer {
  const ExhibitionOrganizer({
    required this.id,
    required this.name,
    required this.isOfficial,
  });

  final int? id;
  final String name;
  final bool isOfficial;

  factory ExhibitionOrganizer.fromJson(
    Map<String, dynamic> json, {
    required String fallbackName,
    required bool official,
  }) {
    final rawName = asString(json['name']).trim();
    return ExhibitionOrganizer(
      id: asPositiveIntOrNull(json['id']),
      name: rawName.isEmpty ? fallbackName : rawName,
      isOfficial: asBool(json['is_official'], fallback: official),
    );
  }
}

class Exhibition {
  const Exhibition({
    required this.id,
    required this.title,
    required this.description,
    required this.cover,
    required this.hasCover,
    required this.cityCode,
    required this.cityName,
    required this.venueName,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.mapUrl,
    required this.startAt,
    required this.endAt,
    required this.organizerName,
    required this.organizer,
    required this.officialUrl,
    required this.sourceType,
    required this.sourceLabel,
    required this.reviewStatus,
    required this.reviewLabel,
    required this.status,
    required this.statusLabel,
    required this.state,
    required this.stateLabel,
    required this.isPublic,
    required this.reviewReason,
    required this.favoriteCount,
    required this.favorited,
    required this.isMine,
    required this.canEdit,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String title;
  final String description;
  final String? cover;
  final bool hasCover;
  final String cityCode;
  final String cityName;
  final String venueName;
  final String address;
  final double? latitude;
  final double? longitude;

  /// 服务端生成的高德地图链接（有坐标用 marker，否则用地址搜索）。
  final String? mapUrl;
  final DateTime? startAt;
  final DateTime? endAt;
  final String organizerName;
  final ExhibitionOrganizer organizer;
  final String? officialUrl;

  /// official / user
  final String sourceType;
  final String sourceLabel;

  /// pending / approved / rejected
  final String reviewStatus;
  final String reviewLabel;

  /// active / offline
  final String status;
  final String statusLabel;

  /// pending / approved / rejected / offline
  final String state;
  final String stateLabel;
  final bool isPublic;
  final String? reviewReason;
  final int favoriteCount;
  final bool favorited;
  final bool isMine;
  final bool canEdit;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isOfficial => sourceType == 'official';
  bool get isUserSubmitted => sourceType != 'official';
  bool get isApproved => state == 'approved';
  bool get isPending => state == 'pending';
  bool get isRejected => state == 'rejected';
  bool get isOffline => state == 'offline';

  /// 列表/详情展示的活动阶段（按当前时间计算）。
  String get phase =>
      exhibitionPhase(startAt?.toIso8601String(), endAt?.toIso8601String());

  String get phaseLabel => exhibitionPhaseLabel(phase);

  String get dateRangeLabel => formatExhibitionRange(
    startAt?.toIso8601String(),
    endAt?.toIso8601String(),
  );

  String get startDateLabel => formatExhibitionDate(startAt?.toIso8601String());

  String get locationLabel =>
      [cityName, venueName].where((part) => part.trim().isNotEmpty).join(' · ');

  bool get hasCoordinates =>
      latitude != null &&
      longitude != null &&
      latitude!.isFinite &&
      longitude!.isFinite;

  /// 用于我的提交/详情的状态说明；公开活动返回空串。
  String get ownerNotice {
    switch (state) {
      case 'pending':
        return '活动正在审核中，仅你可见；通过审核后会公开展示。';
      case 'rejected':
        return reviewReason == null || reviewReason!.trim().isEmpty
            ? '活动未通过审核，修改后可重新提交。'
            : '活动未通过审核：$reviewReason。修改后可重新提交。';
      case 'offline':
        return reviewReason == null || reviewReason!.trim().isEmpty
            ? '活动已被平台下架，修改后可重新提交审核。'
            : '活动已被平台下架：$reviewReason。修改后可重新提交审核。';
      default:
        return '';
    }
  }

  Exhibition copyWith({bool? favorited, int? favoriteCount}) {
    return Exhibition(
      id: id,
      title: title,
      description: description,
      cover: cover,
      hasCover: hasCover,
      cityCode: cityCode,
      cityName: cityName,
      venueName: venueName,
      address: address,
      latitude: latitude,
      longitude: longitude,
      mapUrl: mapUrl,
      startAt: startAt,
      endAt: endAt,
      organizerName: organizerName,
      organizer: organizer,
      officialUrl: officialUrl,
      sourceType: sourceType,
      sourceLabel: sourceLabel,
      reviewStatus: reviewStatus,
      reviewLabel: reviewLabel,
      status: status,
      statusLabel: statusLabel,
      state: state,
      stateLabel: stateLabel,
      isPublic: isPublic,
      reviewReason: reviewReason,
      favoriteCount: favoriteCount ?? this.favoriteCount,
      favorited: favorited ?? this.favorited,
      isMine: isMine,
      canEdit: canEdit,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory Exhibition.fromJson(Map<String, dynamic> json) {
    final rawState = asString(json['state']).trim();
    final reviewStatusRaw = asString(json['review_status']).trim();
    final statusRaw = asString(json['status']).trim();
    final reviewStatus =
        const {'pending', 'approved', 'rejected'}.contains(reviewStatusRaw)
        ? reviewStatusRaw
        : 'pending';
    final status = statusRaw == 'offline' ? 'offline' : 'active';
    final derivedState = status == 'offline' ? 'offline' : reviewStatus;
    final state =
        const {'pending', 'approved', 'rejected', 'offline'}.contains(rawState)
        ? rawState
        : derivedState;

    final organizerJson = asJsonMap(json['organizer']);
    final rawSourceType = asString(json['source_type']).trim();
    final rawOrganizerName = asString(
      json['organizer_name'],
      fallback: asString(organizerJson['name']),
    ).trim();
    final sourceType = rawSourceType == 'official' || rawSourceType == 'user'
        ? rawSourceType
        : (asBool(organizerJson['is_official']) ? 'official' : 'user');
    final organizer = ExhibitionOrganizer.fromJson(
      organizerJson,
      fallbackName: rawOrganizerName.isEmpty ? '未知主办方' : rawOrganizerName,
      official: sourceType == 'official',
    );
    final organizerName = rawOrganizerName.isEmpty
        ? organizer.name
        : rawOrganizerName;
    final cover = asNullableString(json['cover']);
    final hasCover = json.containsKey('has_cover')
        ? asBool(json['has_cover'])
        : cover != null;
    final cityCode = asString(json['city_code']).trim();
    final cityName = asString(json['city_name'], fallback: cityCode).trim();
    final sourceLabelRaw = asString(json['source_label']).trim();
    final reviewLabelRaw = asString(json['review_label']).trim();
    final statusLabelRaw = asString(json['status_label']).trim();
    final stateLabelRaw = asString(json['state_label']).trim();
    final isMine = asBool(json['is_mine']);
    final isPublic = json.containsKey('is_public')
        ? asBool(json['is_public'])
        : state == 'approved';
    final canEdit = json.containsKey('can_edit')
        ? asBool(json['can_edit'])
        : (isMine && state != 'approved');

    return Exhibition(
      id: asInt(json['id']),
      title: asString(json['title']).trim(),
      description: asString(json['description']),
      cover: cover,
      hasCover: hasCover && cover != null,
      cityCode: cityCode,
      cityName: cityName,
      venueName: asString(json['venue_name']).trim(),
      address: asString(json['address']).trim(),
      latitude: _doubleOf(json['latitude']),
      longitude: _doubleOf(json['longitude']),
      mapUrl: asNullableString(json['map_url']),
      startAt: _dateTimeOf(json['start_at']),
      endAt: _dateTimeOf(json['end_at']),
      organizerName: organizerName,
      organizer: organizer,
      officialUrl: asNullableString(json['official_url']),
      sourceType: sourceType,
      sourceLabel: sourceLabelRaw.isEmpty
          ? exhibitionSourceLabel(sourceType)
          : sourceLabelRaw,
      reviewStatus: reviewStatus,
      reviewLabel: reviewLabelRaw.isEmpty
          ? exhibitionReviewLabel(reviewStatus)
          : reviewLabelRaw,
      status: status,
      statusLabel: statusLabelRaw.isEmpty
          ? (status == 'offline' ? '已下架' : '展示中')
          : statusLabelRaw,
      state: state,
      stateLabel: stateLabelRaw.isEmpty
          ? exhibitionStateLabel(state)
          : stateLabelRaw,
      isPublic: isPublic,
      reviewReason: asNullableString(json['review_reason']),
      favoriteCount: asInt(json['favorite_count']),
      favorited: asBool(json['favorited']),
      isMine: isMine,
      canEdit: canEdit,
      createdAt: _dateTimeOf(json['created_at']),
      updatedAt: _dateTimeOf(json['updated_at']),
    );
  }
}

class ExhibitionPage {
  const ExhibitionPage({required this.total, required this.items});

  final int total;
  final List<Exhibition> items;

  factory ExhibitionPage.fromJson(Map<String, dynamic> json) {
    return ExhibitionPage(
      total: asInt(json['total']),
      items: asJsonList(json['items'])
          .map(Exhibition.fromJson)
          .toList(growable: false),
    );
  }
}

class ExhibitionFavoriteResult {
  const ExhibitionFavoriteResult({
    required this.favorited,
    required this.favoriteCount,
  });

  final bool favorited;
  final int favoriteCount;

  factory ExhibitionFavoriteResult.fromJson(Map<String, dynamic> json) {
    return ExhibitionFavoriteResult(
      favorited: asBool(json['favorited']),
      favoriteCount: asInt(json['favorite_count']),
    );
  }
}

/// 创建 / 编辑活动时提交的字段集合；JSON 与 multipart 共用同一份数据。
class ExhibitionDraft {
  const ExhibitionDraft({
    required this.title,
    required this.description,
    required this.cityCode,
    required this.venueName,
    required this.address,
    required this.organizerName,
    required this.startAt,
    required this.endAt,
    this.officialUrl,
    this.latitude,
    this.longitude,
  });

  final String title;
  final String description;
  final String cityCode;
  final String venueName;
  final String address;
  final String organizerName;
  final String? officialUrl;
  final double? latitude;
  final double? longitude;

  /// 本地时间或 UTC 均会转换为 UTC ISO 8601（带 Z）。
  final DateTime startAt;
  final DateTime endAt;

  String? get _cleanUrl {
    final value = officialUrl?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'title': title.trim(),
      'description': description.trim(),
      'city_code': cityCode,
      'venue_name': venueName.trim(),
      'address': address.trim(),
      'organizer_name': organizerName.trim(),
      'start_at': startAt.toUtc().toIso8601String(),
      'end_at': endAt.toUtc().toIso8601String(),
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'official_url': _cleanUrl,
    };
  }

  Map<String, String> toFields() {
    return <String, String>{
      'title': title.trim(),
      'description': description.trim(),
      'city_code': cityCode,
      'venue_name': venueName.trim(),
      'address': address.trim(),
      'organizer_name': organizerName.trim(),
      'start_at': startAt.toUtc().toIso8601String(),
      'end_at': endAt.toUtc().toIso8601String(),
      if (latitude != null) 'latitude': '$latitude',
      if (longitude != null) 'longitude': '$longitude',
      'official_url': ?_cleanUrl,
    };
  }
}

/// 分页追加：按 id 去重并保留服务端顺序。
List<Exhibition> mergeExhibitions(
  Iterable<Exhibition> existing,
  Iterable<Exhibition> incoming,
) {
  final seen = <int>{};
  final merged = <Exhibition>[];
  for (final item in existing.followedBy(incoming)) {
    if (seen.add(item.id)) merged.add(item);
  }
  return merged;
}

/// 是否是可打开的 http(s) 链接（≤500 字符，必须有主机名）。
bool isValidExhibitionUrl(String input) {
  final text = input.trim();
  if (text.isEmpty || text.length > maxExhibitionUrlLength) return false;
  if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(text)) {
    return false;
  }
  if (text.contains(RegExp(r'\s'))) return false;
  final uri = Uri.tryParse(text);
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

/// 解析坐标输入：空串返回 null；非法或越界返回 null。
/// 调用方需区分「留空」和「格式错误」，可先判断 [input.trim().isEmpty]。
double? parseExhibitionCoordinate(String input, {required bool latitude}) {
  final text = input.trim();
  if (text.isEmpty) return null;
  if (!RegExp(r'^-?\d{1,3}(\.\d{1,7})?$').hasMatch(text)) return null;
  final value = double.tryParse(text);
  if (value == null || !value.isFinite) return null;
  if (latitude && (value < -90 || value > 90)) return null;
  if (!latitude && (value < -180 || value > 180)) return null;
  return value;
}

double? _doubleOf(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  final text = value.toString().trim();
  if (text.isEmpty || text == 'null') return null;
  return double.tryParse(text);
}

DateTime? _dateTimeOf(Object? value) {
  final text = value?.toString().trim();
  if (text == null || text.isEmpty || text == 'null') return null;
  return DateTime.tryParse(text);
}
