import 'dart:typed_data';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/models/exhibition_models.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/core/utils/format.dart';
import 'package:coslink_flutter/features/exhibitions/exhibition_detail_screen.dart';
import 'package:coslink_flutter/features/exhibitions/exhibition_edit_screen.dart';
import 'package:coslink_flutter/features/exhibitions/exhibition_repository.dart';
import 'package:coslink_flutter/features/exhibitions/exhibitions_screen.dart';
import 'package:coslink_flutter/features/exhibitions/my_exhibitions_screen.dart';
import 'package:coslink_flutter/features/notifications/notification_models.dart';
import 'package:coslink_flutter/features/profile/profile_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_transport.dart';

Map<String, dynamic> _userJson() => {
  'id': 7,
  'nickname': '小树',
  'email': 'tree@example.org',
  'roles': ['user'],
  'city': '合肥',
  'bio': '',
  'avatar': null,
};

Map<String, dynamic> _loginResponse() => envelope({
  'user': _userJson(),
  'access_token': 'access-1',
  'refresh_token': 'refresh-1',
});

Map<String, dynamic> _cityJson(String code, String name, int count) => {
  'code': code,
  'name': name,
  'count': count,
};

Map<String, dynamic> _eventJson({
  int id = 1,
  String title = '合肥夏日ACG嘉年华',
  String description = '同城同好见面，现场有舞台、摊位与合影区。',
  String sourceType = 'user',
  String state = 'approved',
  bool isMine = false,
  String? reviewReason,
  int favoriteCount = 2,
  bool favorited = false,
  Object? cover,
  String cityCode = 'hefei',
  String cityName = '合肥',
  String venueName = '合肥滨湖国际会展中心',
  String address = '安徽省合肥市包河区锦绣大道',
  String organizerName = '合肥ACG同好会',
  String? officialUrl = 'https://example.org/hefei-acg',
  String? startAt = '2030-05-01T02:00:00Z',
  String? endAt = '2030-05-01T10:00:00Z',
  double latitude = 31.7469,
  double longitude = 117.2996,
  bool isPublic = true,
  bool canEdit = false,
}) {
  final status = state == 'offline' ? 'offline' : 'active';
  final reviewStatus = state == 'offline' ? 'approved' : state;
  final official = sourceType == 'official';
  return <String, dynamic>{
    'id': id,
    'title': title,
    'description': description,
    'cover': cover,
    'has_cover': cover != null,
    'city_code': cityCode,
    'city_name': cityName,
    'venue_name': venueName,
    'address': address,
    'latitude': latitude,
    'longitude': longitude,
    'map_url':
        'https://uri.amap.com/marker?position=$longitude,$latitude&name=$venueName',
    'start_at': startAt,
    'end_at': endAt,
    'organizer_name': organizerName,
    'organizer': {
      'id': official ? null : 7,
      'name': organizerName,
      'is_official': official,
    },
    'official_url': officialUrl,
    'source_type': sourceType,
    'source_label': official ? '平台官方' : '用户提交',
    'review_status': reviewStatus,
    'review_label': switch (reviewStatus) {
      'approved' => '已通过',
      'rejected' => '已驳回',
      _ => '待审核',
    },
    'status': status,
    'status_label': status == 'offline' ? '已下架' : '展示中',
    'state': state,
    'state_label': switch (state) {
      'approved' => '已通过',
      'rejected' => '已驳回',
      'offline' => '已下架',
      _ => '待审核',
    },
    'is_public': isPublic,
    'review_reason': reviewReason,
    'favorite_count': favoriteCount,
    'favorited': favorited,
    'is_mine': isMine,
    'can_edit': canEdit,
    'created_at': '2026-12-29T12:00:00Z',
    'updated_at': '2026-12-29T12:00:00Z',
  };
}

Map<String, dynamic> _pageJson(List<Map<String, dynamic>> items) => {
  'total': items.length,
  'items': items,
};

Future<AuthController> _auth(
  FakeTransport transport, {
  required bool signedIn,
}) async {
  final store = MemorySessionStore();
  if (signedIn) {
    await store.write(const Tokens('access-1', 'refresh-1'));
  }
  final auth = AuthController(
    repository: AuthRepository(transport: transport, store: store),
  );
  await auth.restore();
  return auth;
}

Widget _host(AuthController auth, Widget home) {
  return AppScope(
    auth: auth,
    theme: ThemeController(),
    child: MaterialApp(theme: CoslinkTheme.light(), home: home),
  );
}

void _prepareView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 3900);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 漫展 Widget 测试用内存后端：路径、分页、收藏、我的提交与封面行为与真实接口一致。
class _FakeExhibitionBackend {
  _FakeExhibitionBackend({
    List<Map<String, dynamic>>? events,
    List<Map<String, dynamic>>? cities,
  }) : events = [...?events],
       cities = [...?cities];

  final List<Map<String, dynamic>> events;
  final List<Map<String, dynamic>> cities;
  final Set<int> favorites = {};
  final Map<int, int> _favoriteCounts = {};
  final List<FakeRequest> posts = [];
  final List<FakeRequest> puts = [];
  int _nextId = 100;

  late final FakeTransport transport = FakeTransport(_handle);

  Map<String, dynamic>? _event(int id) {
    for (final event in events) {
      if (event['id'] == id) return event;
    }
    return null;
  }

  int _countOf(int id) {
    final base = _event(id)?['favorite_count'] as int? ?? 0;
    final count = _favoriteCounts[id] ?? base;
    return count;
  }

  Map<String, dynamic> _view(
    Map<String, dynamic> event, {
    required bool signedIn,
  }) {
    final id = event['id'] as int;
    final mine = signedIn && event['is_mine'] == true;
    final view = Map<String, dynamic>.from(event);
    view['is_mine'] = mine;
    view['can_edit'] = mine && event['state'] != 'approved';
    view['favorited'] = signedIn && favorites.contains(id);
    view['favorite_count'] = _countOf(id);
    return view;
  }

  Future<Map<String, dynamic>> _handle(FakeRequest request) async {
    final path = request.path;
    final method = request.method;
    final signedIn = request.bearer == 'access-1';
    if (path == 'auth/login' || path == 'auth/register') {
      return _loginResponse();
    }
    if (path == 'users/profile') return envelope(_userJson());
    if (method == 'GET' && path == 'exhibitions/cities') {
      return envelope({'total': cities.length, 'items': cities});
    }
    if (method == 'GET' && path == 'exhibitions') {
      final city = request.query?['city'] ?? '';
      final time = request.query?['time'] ?? 'upcoming';
      final items = events
          .where((e) => e['is_public'] == true)
          .where(
            (e) =>
                city.isEmpty ||
                e['city_code'] == city ||
                e['city_name'] == city,
          )
          .map((e) => _view(e, signedIn: signedIn))
          .toList();
      return envelope(_pageJson(items)..['time_echo'] = time);
    }
    if (method == 'GET' && path == 'exhibitions/mine') {
      if (!signedIn) throw apiFailure(401, '请重新登录');
      final mine = events
          .where((e) => e['is_mine'] == true)
          .map((e) => _view(e, signedIn: true))
          .toList();
      return envelope(_pageJson(mine));
    }
    if (method == 'GET' && path == 'exhibitions/favorites') {
      if (!signedIn) throw apiFailure(401, '请重新登录');
      final mine = events
          .where((e) => e['is_public'] == true && favorites.contains(e['id']))
          .map((e) => _view(e, signedIn: true))
          .toList();
      return envelope(_pageJson(mine));
    }
    if (method == 'POST' && path == 'exhibitions') {
      posts.add(request);
      if (!signedIn) throw apiFailure(401, '请重新登录');
      final body = request.body ?? {...?request.form?.fields};
      final cityCode = '${body['city_code'] ?? 'hefei'}';
      String? cityName;
      for (final city in cities) {
        if (city['code'] == cityCode) cityName = city['name'] as String;
      }
      final created = _eventJson(
        id: _nextId++,
        title: '${body['title'] ?? ''}',
        description: '${body['description'] ?? ''}',
        state: 'pending',
        isMine: true,
        isPublic: false,
        canEdit: true,
        favoriteCount: 0,
        cover: request.form == null ? null : 'data:image/jpeg;base64,aGVsbG8=',
        cityCode: cityCode,
        cityName: cityName ?? '合肥',
        venueName: '${body['venue_name'] ?? ''}',
        address: '${body['address'] ?? ''}',
        organizerName: '${body['organizer_name'] ?? ''}',
        officialUrl: body['official_url'] as String?,
        startAt: '${body['start_at'] ?? ''}',
        endAt: '${body['end_at'] ?? ''}',
        latitude: double.tryParse('${body['latitude'] ?? 0}') ?? 0,
        longitude: double.tryParse('${body['longitude'] ?? 0}') ?? 0,
        reviewReason: null,
      );
      events.insert(0, created);
      return envelope(_view(created, signedIn: true));
    }
    if (path.startsWith('exhibitions/')) {
      final segments = path.split('/');
      final id = int.tryParse(segments[1]) ?? 0;
      final event = _event(id);
      if (event == null) throw apiFailure(404, '活动不存在');
      if (segments.length == 2 && method == 'GET') {
        final mine = signedIn && event['is_mine'] == true;
        if (event['is_public'] != true && !mine) {
          throw apiFailure(404, '活动不存在');
        }
        return envelope(_view(event, signedIn: signedIn));
      }
      if (segments.length == 2 && method == 'PUT') {
        puts.add(request);
        if (!signedIn || event['is_mine'] != true) {
          throw apiFailure(404, '活动不存在');
        }
        if (event['state'] == 'approved') {
          throw apiFailure(409, '已通过审核的活动不可直接修改，请联系平台下架后再编辑');
        }
        final body = request.body ?? const <String, dynamic>{};
        event['title'] = body['title'];
        event['description'] = body['description'];
        event['venue_name'] = body['venue_name'];
        event['address'] = body['address'];
        event['organizer_name'] = body['organizer_name'];
        event['official_url'] = body['official_url'];
        event['start_at'] = body['start_at'];
        event['end_at'] = body['end_at'];
        event['state'] = 'pending';
        event['review_status'] = 'pending';
        event['state_label'] = '待审核';
        event['review_label'] = '待审核';
        event['is_public'] = false;
        event['review_reason'] = null;
        return envelope(_view(event, signedIn: true));
      }
      if (segments.length == 3 && segments[2] == 'favorite') {
        if (!signedIn) throw apiFailure(401, '请重新登录');
        if (event['is_public'] != true) throw apiFailure(404, '活动不存在');
        if (method == 'POST') {
          favorites.add(id);
        } else if (method == 'DELETE') {
          favorites.remove(id);
        } else {
          throw StateError('unhandled $method $path');
        }
        final base = event['favorite_count'] as int? ?? 0;
        if (!_favoriteCounts.containsKey(id)) _favoriteCounts[id] = base;
        _favoriteCounts[id] =
            (_favoriteCounts[id]! + (method == 'POST' ? 1 : -1)).clamp(
              0,
              999999,
            );
        // 首次收藏：原 base 已包含旧状态，POST 后 +1；测试事件默认未收藏。
        return envelope({
          'favorited': favorites.contains(id),
          'favorite_count': _favoriteCounts[id],
        });
      }
      if (segments.length == 3 && segments[2] == 'cover') {
        if (!signedIn || event['is_mine'] != true) {
          throw apiFailure(404, '活动不存在');
        }
        if (method == 'POST') {
          event['cover'] = 'data:image/jpeg;base64,aGVsbG8=';
          event['has_cover'] = true;
        } else if (method == 'DELETE') {
          event['cover'] = null;
          event['has_cover'] = false;
        }
        return envelope(_view(event, signedIn: true));
      }
    }
    throw StateError('unhandled $method $path');
  }
}

void main() {
  group('漫展模型与来源标识', () {
    test('用户提交活动标注来源与审核状态，非官方', () {
      final item = Exhibition.fromJson(
        _eventJson(
          cover: 'data:image/jpeg;base64,aGVsbG8=',
          favoriteCount: 4,
          favorited: true,
        ),
      );
      expect(item.id, 1);
      expect(item.title, '合肥夏日ACG嘉年华');
      expect(item.sourceType, 'user');
      expect(item.sourceLabel, '用户提交');
      expect(item.isOfficial, isFalse);
      expect(item.isUserSubmitted, isTrue);
      expect(item.state, 'approved');
      expect(item.stateLabel, '已通过');
      expect(item.reviewLabel, '已通过');
      expect(item.isPublic, isTrue);
      expect(item.canEdit, isFalse);
      expect(item.isMine, isFalse);
      expect(item.cover, 'data:image/jpeg;base64,aGVsbG8=');
      expect(item.hasCover, isTrue);
      expect(item.cityCode, 'hefei');
      expect(item.cityName, '合肥');
      expect(item.venueName, '合肥滨湖国际会展中心');
      expect(item.address, contains('锦绣大道'));
      expect(item.latitude, 31.7469);
      expect(item.longitude, 117.2996);
      expect(item.hasCoordinates, isTrue);
      expect(item.mapUrl, contains('uri.amap.com/marker'));
      expect(item.organizer.id, 7);
      expect(item.organizer.name, '合肥ACG同好会');
      expect(item.organizer.isOfficial, isFalse);
      expect(item.organizerName, '合肥ACG同好会');
      expect(item.officialUrl, 'https://example.org/hefei-acg');
      expect(item.favoriteCount, 4);
      expect(item.startAt, DateTime.utc(2030, 5, 1, 2));
      expect(item.endAt, DateTime.utc(2030, 5, 1, 10));
      expect(item.phase, 'upcoming');
      expect(item.dateRangeLabel, contains('2030年5月1日'));
      expect(item.locationLabel, '合肥 · 合肥滨湖国际会展中心');
    });

    test('官方活动来源为平台官方，主办方标记官方', () {
      final item = Exhibition.fromJson(
        _eventJson(
          sourceType: 'official',
          organizerName: 'COSLINK 官方',
          isPublic: true,
        ),
      );
      expect(item.sourceType, 'official');
      expect(item.sourceLabel, '平台官方');
      expect(item.isOfficial, isTrue);
      expect(item.organizer.isOfficial, isTrue);
      expect(item.organizer.id, isNull);
      expect(item.organizerName, 'COSLINK 官方');
      expect(item.officialUrl, 'https://example.org/hefei-acg');
    });

    test('待审核 / 已驳回 / 已下架的本人状态与原因', () {
      final pending = Exhibition.fromJson(
        _eventJson(
          state: 'pending',
          isMine: true,
          canEdit: true,
          isPublic: false,
          reviewReason: null,
        ),
      );
      expect(pending.isPending, isTrue);
      expect(pending.isPublic, isFalse);
      expect(pending.canEdit, isTrue);
      expect(pending.stateLabel, '待审核');
      expect(pending.ownerNotice, contains('正在审核中'));

      final rejected = Exhibition.fromJson(
        _eventJson(
          state: 'rejected',
          isMine: true,
          canEdit: true,
          isPublic: false,
          reviewReason: '活动信息不完整',
        ),
      );
      expect(rejected.isRejected, isTrue);
      expect(rejected.reviewReason, '活动信息不完整');
      expect(rejected.stateLabel, '已驳回');
      expect(rejected.ownerNotice, contains('活动信息不完整'));
      expect(rejected.ownerNotice, contains('重新提交'));

      final offline = Exhibition.fromJson(
        _eventJson(
          state: 'offline',
          isMine: true,
          canEdit: true,
          isPublic: false,
          reviewReason: '主办方资质待补充',
        ),
      );
      expect(offline.isOffline, isTrue);
      expect(offline.status, 'offline');
      expect(offline.statusLabel, '已下架');
      expect(offline.stateLabel, '已下架');
      expect(offline.ownerNotice, contains('已被平台下架'));
      expect(offline.ownerNotice, contains('主办方资质待补充'));
    });

    test('缺省字段与非法值容错，派生 state 与来源', () {
      final bare = Exhibition.fromJson(const {'id': '9'});
      expect(bare.id, 9);
      expect(bare.title, '');
      expect(bare.sourceType, 'user');
      expect(bare.sourceLabel, '用户提交');
      expect(bare.state, 'pending');
      expect(bare.stateLabel, '待审核');
      expect(bare.reviewLabel, '待审核');
      expect(bare.status, 'active');
      expect(bare.statusLabel, '展示中');
      expect(bare.isPublic, isFalse);
      expect(bare.cover, isNull);
      expect(bare.hasCover, isFalse);
      expect(bare.latitude, isNull);
      expect(bare.longitude, isNull);
      expect(bare.mapUrl, isNull);
      expect(bare.organizerName, '未知主办方');
      expect(bare.organizer.name, '未知主办方');
      expect(bare.favoriteCount, 0);
      expect(bare.favorited, isFalse);
      expect(bare.canEdit, isFalse);
      expect(bare.dateRangeLabel, '时间待定 – 时间待定');
      expect(bare.ownerNotice, contains('正在审核中'));

      final derivedApproved = Exhibition.fromJson(const {
        'id': 2,
        'review_status': 'approved',
        'status': 'active',
        'source_type': 'official',
        'organizer': {'name': '官方', 'is_official': true},
        'is_public': true,
      });
      expect(derivedApproved.state, 'approved');
      expect(derivedApproved.isOfficial, isTrue);
      expect(derivedApproved.organizer.name, '官方');

      final derivedOffline = Exhibition.fromJson(const {
        'id': 3,
        'review_status': 'approved',
        'status': 'offline',
      });
      expect(derivedOffline.state, 'offline');
      expect(derivedOffline.isPublic, isFalse);

      final bad = Exhibition.fromJson(const {
        'id': 4,
        'latitude': 'oops',
        'longitude': '',
        'cover': 'null',
        'favorite_count': '6',
      });
      expect(bad.latitude, isNull);
      expect(bad.longitude, isNull);
      expect(bad.cover, isNull);
      expect(bad.favoriteCount, 6);
    });

    test('copyWith 仅更新收藏状态与计数；mergeExhibitions 按 id 去重', () {
      final item = Exhibition.fromJson(_eventJson(favoriteCount: 2));
      final next = item.copyWith(favorited: true, favoriteCount: 3);
      expect(next.favorited, isTrue);
      expect(next.favoriteCount, 3);
      expect(next.id, item.id);
      expect(next.title, item.title);
      expect(next.sourceLabel, item.sourceLabel);
      expect(item.favorited, isFalse);

      final merged = mergeExhibitions(
        [
          Exhibition.fromJson(_eventJson(id: 3, title: '旧')),
          Exhibition.fromJson(_eventJson(id: 2)),
        ],
        [
          Exhibition.fromJson(_eventJson(id: 2, title: '新')),
          Exhibition.fromJson(_eventJson(id: 1)),
        ],
      );
      expect(merged.map((e) => e.id).toList(), [3, 2, 1]);
      expect(merged[1].title, '合肥夏日ACG嘉年华');
    });

    test('活动草稿 JSON 与 multipart 字段一致，UTC 时间与可选字段正确', () {
      final draft = ExhibitionDraft(
        title: '  合肥夏日ACG嘉年华  ',
        description: '  活动介绍  ',
        cityCode: 'hefei',
        venueName: '  合肥滨湖国际会展中心  ',
        address: '  安徽省合肥市包河区锦绣大道  ',
        organizerName: '  合肥ACG同好会  ',
        officialUrl: '  https://example.org/hefei-acg  ',
        latitude: 31.7469,
        longitude: 117.2996,
        startAt: DateTime.utc(2030, 5, 1, 2),
        endAt: DateTime.utc(2030, 5, 1, 10),
      );
      final json = draft.toJson();
      expect(json['title'], '合肥夏日ACG嘉年华');
      expect(json['description'], '活动介绍');
      expect(json['city_code'], 'hefei');
      expect(json['venue_name'], '合肥滨湖国际会展中心');
      expect(json['address'], '安徽省合肥市包河区锦绣大道');
      expect(json['organizer_name'], '合肥ACG同好会');
      expect(json['official_url'], 'https://example.org/hefei-acg');
      expect(json['start_at'], '2030-05-01T02:00:00.000Z');
      expect(json['end_at'], '2030-05-01T10:00:00.000Z');
      expect(json['latitude'], 31.7469);
      expect(json['longitude'], 117.2996);
      final fields = draft.toFields();
      expect(fields['title'], '合肥夏日ACG嘉年华');
      expect(fields['latitude'], '31.7469');
      expect(fields['longitude'], '117.2996');
      expect(fields['official_url'], 'https://example.org/hefei-acg');
      expect(fields['start_at'], '2030-05-01T02:00:00.000Z');

      final blank = ExhibitionDraft(
        title: 'A',
        description: 'B',
        cityCode: 'hefei',
        venueName: 'C',
        address: 'D',
        organizerName: 'E',
        officialUrl: '   ',
        startAt: DateTime.utc(2030, 5, 1, 2),
        endAt: DateTime.utc(2030, 5, 1, 3),
      );
      expect(blank.toJson()['official_url'], isNull);
      expect(blank.toJson().containsKey('latitude'), isFalse);
      expect(blank.toFields().containsKey('official_url'), isFalse);
    });

    test('漫展日期/阶段格式化与通知类型标签', () {
      final sameDay = formatExhibitionRange(
        DateTime(2026, 12, 30, 10).toIso8601String(),
        DateTime(2026, 12, 30, 18).toIso8601String(),
      );
      expect(sameDay, '2026年12月30日 周三 10:00–18:00');
      final crossDay = formatExhibitionRange(
        DateTime(2026, 12, 30, 10).toIso8601String(),
        DateTime(2027, 1, 2, 18).toIso8601String(),
      );
      expect(crossDay, contains('2026年12月30日 周三 10:00'));
      expect(crossDay, contains('2027年1月2日 周六 18:00'));

      final start = DateTime.utc(2026, 12, 30, 2);
      final end = DateTime.utc(2026, 12, 30, 10);
      expect(
        exhibitionPhase(
          start.toIso8601String(),
          end.toIso8601String(),
          now: DateTime.utc(2026, 12, 30, 1),
        ),
        'upcoming',
      );
      expect(
        exhibitionPhase(
          start.toIso8601String(),
          end.toIso8601String(),
          now: DateTime.utc(2026, 12, 30, 5),
        ),
        'ongoing',
      );
      expect(
        exhibitionPhase(
          start.toIso8601String(),
          end.toIso8601String(),
          now: DateTime.utc(2026, 12, 30, 11),
        ),
        'past',
      );
      expect(exhibitionPhaseLabel('upcoming'), '即将开始');
      expect(exhibitionPhaseLabel('ongoing'), '进行中');
      expect(exhibitionPhaseLabel('past'), '已结束');

      expect(notificationKindLabel('exhibition_review'), '漫展审核');
      expect(notificationKindLabel('exhibition_offline'), '漫展下架');
      expect(notificationKindLabel('exhibition_restored'), '漫展恢复');
    });

    test('链接与坐标校验', () {
      expect(isValidExhibitionUrl('https://example.org/a'), isTrue);
      expect(isValidExhibitionUrl('http://example.org'), isTrue);
      expect(isValidExhibitionUrl('https://example.org/a?b=1'), isTrue);
      expect(isValidExhibitionUrl(''), isFalse);
      expect(isValidExhibitionUrl('example.org'), isFalse);
      expect(isValidExhibitionUrl('ftp://example.org'), isFalse);
      expect(isValidExhibitionUrl('javascript:alert(1)'), isFalse);
      expect(isValidExhibitionUrl('https://example.org/a b'), isFalse);
      expect(isValidExhibitionUrl('https://example.org/${'a' * 500}'), isFalse);

      expect(parseExhibitionCoordinate('', latitude: true), isNull);
      expect(parseExhibitionCoordinate('31.7469', latitude: true), 31.7469);
      expect(parseExhibitionCoordinate('-90', latitude: true), -90);
      expect(parseExhibitionCoordinate('90.1', latitude: true), isNull);
      expect(parseExhibitionCoordinate('31.12345678', latitude: true), isNull);
      expect(parseExhibitionCoordinate('117.2996', latitude: false), 117.2996);
      expect(parseExhibitionCoordinate('-180', latitude: false), -180);
      expect(parseExhibitionCoordinate('181', latitude: false), isNull);
      expect(parseExhibitionCoordinate('abc', latitude: false), isNull);
      expect(parseExhibitionCoordinate('31.7.1', latitude: true), isNull);
    });
  });

  group('ExhibitionRepository 接口契约', () {
    test('列表匿名请求携带 city/time/page，解析分页与收藏状态', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'exhibitions');
        expect(request.bearer, isNull);
        expect(request.query, {'city': 'hefei', 'time': 'past', 'page': '2'});
        return envelope({
          'total': 21,
          'items': [
            _eventJson(id: 2, sourceType: 'official', title: '官方漫展'),
            _eventJson(id: 1),
          ],
        });
      });
      final repo = ExhibitionRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      final page = await repo.list(city: 'hefei', time: 'past', page: 2);
      expect(page.total, 21);
      expect(page.items.map((e) => e.id).toList(), [2, 1]);
      expect(page.items.first.isOfficial, isTrue);
      expect(page.items.first.sourceLabel, '平台官方');
    });

    test('列表非法时间筛选抛 ArgumentError 且不发请求；城市列表解析', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'exhibitions/cities') {
          expect(request.method, 'GET');
          return envelope({
            'total': 2,
            'items': [
              _cityJson('hefei', '合肥', 2),
              _cityJson('beijing', '北京', 0),
            ],
          });
        }
        throw StateError('不应发起请求：${request.path}');
      });
      final repo = ExhibitionRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await expectLater(repo.list(time: 'tomorrow'), throwsArgumentError);
      expect(fake.requests, isEmpty);
      final cities = await repo.cities();
      expect(cities.map((c) => c.code).toList(), ['hefei', 'beijing']);
      expect(cities.first.name, '合肥');
      expect(cities.first.count, 2);
      expect(cities.last.count, 0);
    });

    test('已登录公开读与详情携带 Bearer，匿名读不带', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        if (request.path == 'exhibitions/5') {
          return envelope(_eventJson(id: 5, favorited: true));
        }
        if (request.path == 'exhibitions') {
          return envelope(_pageJson([_eventJson(id: 5)]));
        }
        if (request.path == 'users/profile') return envelope(_userJson());
        throw StateError('unexpected ${request.path}');
      });
      final anon = ExhibitionRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      final anonDetail = await anon.detail(5);
      expect(anonDetail.id, 5);
      final anonList = await anon.list();
      expect(anonList.total, 1);
      final anonDetailRequest = fake.requests.lastWhere(
        (r) => r.path == 'exhibitions/5',
      );
      expect(anonDetailRequest.bearer, isNull);
      final anonListRequest = fake.requests.lastWhere(
        (r) => r.path == 'exhibitions',
      );
      expect(anonListRequest.query?['time'], 'upcoming');
      expect(anonListRequest.bearer, isNull);

      final auth = AuthRepository(transport: fake, store: MemorySessionStore());
      await auth.login('tree@example.org', 'password1234');
      final repo = ExhibitionRepository(auth);
      final detail = await repo.detail(5);
      expect(detail.favorited, isTrue);
      await repo.list();
      final signedDetail = fake.requests.lastWhere(
        (r) => r.path == 'exhibitions/5',
      );
      expect(signedDetail.bearer, 'access-1');
      final signedList = fake.requests.lastWhere(
        (r) => r.path == 'exhibitions',
      );
      expect(signedList.bearer, 'access-1');
    });

    test('收藏与取消收藏：幂等结果解析、需要登录', () async {
      var favoritedCount = 0;
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        if (request.path == 'exhibitions/1/favorite') {
          expect(request.bearer, 'access-1');
          if (request.method == 'POST') {
            favoritedCount = 1;
            return envelope({'favorited': true, 'favorite_count': 3});
          }
          if (request.method == 'DELETE') {
            favoritedCount = 0;
            return envelope({'favorited': false, 'favorite_count': 2});
          }
        }
        if (request.path == 'users/profile') return envelope(_userJson());
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final repo = ExhibitionRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await expectLater(repo.favorite(1), throwsA(isA<ApiException>()));
      expect(fake.requests, isEmpty);

      final auth = await _auth(fake, signedIn: true);
      final signedRepo = ExhibitionRepository(auth.repository);
      final liked = await signedRepo.favorite(1);
      expect(liked.favorited, isTrue);
      expect(liked.favoriteCount, 3);
      expect(favoritedCount, 1);
      final unliked = await signedRepo.unfavorite(1);
      expect(unliked.favorited, isFalse);
      expect(unliked.favoriteCount, 2);
      expect(favoritedCount, 0);
      await expectLater(signedRepo.favorite(0), throwsArgumentError);
      await expectLater(signedRepo.favorite(-1), throwsArgumentError);
    });

    test('我的提交与收藏列表需要登录并携带分页参数', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        if (request.path == 'users/profile') return envelope(_userJson());
        if (request.path == 'exhibitions/mine') {
          expect(request.bearer, 'access-1');
          expect(request.query, {'page': '2'});
          return envelope({
            'total': 3,
            'items': [
              _eventJson(
                id: 8,
                state: 'rejected',
                isMine: true,
                canEdit: true,
                isPublic: false,
                reviewReason: '信息不完整',
              ),
            ],
          });
        }
        if (request.path == 'exhibitions/favorites') {
          expect(request.bearer, 'access-1');
          expect(request.query, {'page': '1'});
          return envelope({
            'total': 1,
            'items': [_eventJson(id: 1, favorited: true)],
          });
        }
        throw StateError('unexpected ${request.path}');
      });
      final repo = ExhibitionRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await expectLater(repo.mine(), throwsA(isA<ApiException>()));
      await expectLater(repo.favorites(), throwsA(isA<ApiException>()));

      final signedRepo = ExhibitionRepository(
        (await _auth(fake, signedIn: true)).repository,
      );
      final mine = await signedRepo.mine(page: 2);
      expect(mine.total, 3);
      expect(mine.items.single.state, 'rejected');
      expect(mine.items.single.ownerNotice, contains('信息不完整'));
      final favorites = await signedRepo.favorites();
      expect(favorites.total, 1);
      expect(favorites.items.single.favorited, isTrue);
      await expectLater(signedRepo.mine(page: 0), throwsArgumentError);
    });

    test('提交无封面走 JSON，有封面走 multipart；编辑、封面、删除封面', () async {
      final coverBytes = Uint8List.fromList([1, 2, 3, 4]);
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        if (request.path == 'users/profile') return envelope(_userJson());
        if (request.method == 'POST' && request.path == 'exhibitions') {
          expect(request.bearer, 'access-1');
          if (request.form != null) {
            expect(request.form!.fields['title'], '带封面的漫展');
            expect(request.form!.fields['city_code'], 'hefei');
            expect(
              request.form!.fields['start_at'],
              '2030-05-01T02:00:00.000Z',
            );
            expect(request.form!.file?.field, 'cover');
            expect(request.form!.file?.bytes, coverBytes);
            expect(request.form!.file?.filename, 'image.jpg');
            return envelope(
              _eventJson(
                id: 31,
                title: '带封面的漫展',
                state: 'pending',
                isMine: true,
                isPublic: false,
                canEdit: true,
                cover: 'data:image/jpeg;base64,AQIDBA==',
              ),
            );
          }
          expect(request.body?['title'], '纯文字漫展');
          expect(request.body?['city_code'], 'hefei');
          expect(request.body?['organizer_name'], '主办方');
          expect(request.body?['latitude'], 31.7469);
          expect(request.body?['longitude'], 117.2996);
          expect(request.body?['official_url'], null);
          expect(request.body?['start_at'], '2030-05-01T02:00:00.000Z');
          return envelope(
            _eventJson(
              id: 30,
              title: '纯文字漫展',
              state: 'pending',
              isMine: true,
              isPublic: false,
              canEdit: true,
            ),
          );
        }
        if (request.method == 'PUT' && request.path == 'exhibitions/30') {
          expect(request.body?['title'], '修改后的漫展');
          return envelope(
            _eventJson(
              id: 30,
              title: '修改后的漫展',
              state: 'pending',
              isMine: true,
              isPublic: false,
              canEdit: true,
            ),
          );
        }
        if (request.method == 'POST' &&
            request.path == 'exhibitions/30/cover') {
          expect(request.form?.file?.field, 'cover');
          expect(request.form?.file?.bytes, coverBytes);
          return envelope(
            _eventJson(
              id: 30,
              title: '修改后的漫展',
              state: 'pending',
              isMine: true,
              isPublic: false,
              canEdit: true,
              cover: 'data:image/jpeg;base64,AQIDBA==',
            ),
          );
        }
        if (request.method == 'DELETE' &&
            request.path == 'exhibitions/30/cover') {
          return envelope(
            _eventJson(
              id: 30,
              title: '修改后的漫展',
              state: 'pending',
              isMine: true,
              isPublic: false,
              canEdit: true,
            ),
          );
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final repo = ExhibitionRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      final draft = ExhibitionDraft(
        title: '纯文字漫展',
        description: '介绍',
        cityCode: 'hefei',
        venueName: '场馆',
        address: '地址',
        organizerName: '主办方',
        latitude: 31.7469,
        longitude: 117.2996,
        startAt: DateTime.utc(2030, 5, 1, 2),
        endAt: DateTime.utc(2030, 5, 1, 10),
      );
      await expectLater(repo.submit(draft), throwsA(isA<ApiException>()));

      final signedRepo = ExhibitionRepository(
        (await _auth(fake, signedIn: true)).repository,
      );
      final created = await signedRepo.submit(draft);
      expect(created.id, 30);
      expect(created.isPending, isTrue);
      expect(created.isMine, isTrue);
      expect(created.canEdit, isTrue);

      final withCover = await signedRepo.submit(
        ExhibitionDraft(
          title: '带封面的漫展',
          description: '介绍',
          cityCode: 'hefei',
          venueName: '场馆',
          address: '地址',
          organizerName: '主办方',
          startAt: DateTime.utc(2030, 5, 1, 2),
          endAt: DateTime.utc(2030, 5, 1, 10),
        ),
        cover: coverBytes,
      );
      expect(withCover.id, 31);
      expect(withCover.cover, 'data:image/jpeg;base64,AQIDBA==');

      final updated = await signedRepo.update(
        30,
        ExhibitionDraft(
          title: '修改后的漫展',
          description: '介绍',
          cityCode: 'hefei',
          venueName: '场馆',
          address: '地址',
          organizerName: '主办方',
          startAt: DateTime.utc(2030, 5, 1, 2),
          endAt: DateTime.utc(2030, 5, 1, 10),
        ),
      );
      expect(updated.title, '修改后的漫展');

      final afterCover = await signedRepo.uploadCover(30, coverBytes);
      expect(afterCover.hasCover, isTrue);
      final removed = await signedRepo.removeCover(30);
      expect(removed.hasCover, isFalse);
      await expectLater(
        signedRepo.uploadCover(30, Uint8List(0)),
        throwsArgumentError,
      );
    });
  });

  group('漫展页面交互', () {
    testWidgets('列表展示来源与审核状态，城市与时间筛选发出对应请求', (tester) async {
      _prepareView(tester);
      final backend = _FakeExhibitionBackend(
        events: [
          _eventJson(id: 1, title: '合肥夏日ACG嘉年华'),
          _eventJson(
            id: 2,
            title: '上海冬日同人展',
            cityCode: 'shanghai',
            cityName: '上海',
            sourceType: 'official',
            organizerName: 'COSLINK 官方',
            favoriteCount: 5,
          ),
        ],
        cities: [
          _cityJson('hefei', '合肥', 1),
          _cityJson('shanghai', '上海', 1),
          _cityJson('beijing', '北京', 0),
        ],
      );
      final auth = await _auth(backend.transport, signedIn: false);
      await tester.pumpWidget(_host(auth, const ExhibitionsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('漫展'), findsOneWidget);
      expect(find.text('下一场漫展\n和同好见面'), findsOneWidget);
      expect(find.text('合肥夏日ACG嘉年华'), findsOneWidget);
      expect(find.text('上海冬日同人展'), findsOneWidget);
      // 来源必须明确：用户提交与平台官方区分，同时标注已通过审核。
      expect(find.text('用户提交'), findsOneWidget);
      expect(find.text('平台官方'), findsOneWidget);
      expect(find.text('已通过'), findsNWidgets(2));
      expect(find.text('全部城市 · 近期 共 2 场活动'), findsOneWidget);
      expect(find.text('合肥'), findsOneWidget);
      expect(find.text('上海'), findsOneWidget);
      expect(find.text('北京'), findsOneWidget);
      expect(find.text('2 人收藏'), findsOneWidget);
      expect(find.text('5 人收藏'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('exhibition-time-ongoing')));
      await tester.pumpAndSettle();
      expect(
        backend.transport.requests
            .lastWhere((r) => r.path == 'exhibitions')
            .query?['time'],
        'ongoing',
      );
      expect(find.text('全部城市 · 进行中 共 2 场活动'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('exhibition-city-hefei')));
      await tester.pumpAndSettle();
      final lastList = backend.transport.requests.lastWhere(
        (r) => r.path == 'exhibitions',
      );
      expect(lastList.query?['city'], 'hefei');
      expect(lastList.query?['time'], 'ongoing');
      expect(find.text('合肥 · 进行中 共 1 场活动'), findsOneWidget);
      expect(find.text('合肥夏日ACG嘉年华'), findsOneWidget);
      expect(find.text('上海冬日同人展'), findsNothing);
    });

    testWidgets('空列表提示与筛选重置', (tester) async {
      _prepareView(tester);
      final backend = _FakeExhibitionBackend(
        events: const [],
        cities: [_cityJson('hefei', '合肥', 0)],
      );
      final auth = await _auth(backend.transport, signedIn: false);
      await tester.pumpWidget(_host(auth, const ExhibitionsScreen()));
      await tester.pumpAndSettle();
      expect(find.text('暂时没有符合条件的漫展'), findsOneWidget);
      expect(find.text('提交漫展'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('exhibition-time-past')));
      await tester.pumpAndSettle();
      expect(find.text('暂时没有符合条件的漫展'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('exhibition-reset-filters')));
      await tester.pumpAndSettle();
      final last = backend.transport.requests.lastWhere(
        (r) => r.path == 'exhibitions',
      );
      expect(last.query?['time'], 'upcoming');
      expect(last.query?['city'], '');
      expect(find.text('暂时没有符合条件的漫展'), findsOneWidget);
    });

    testWidgets('游客在详情点收藏会展开登录，登录后自动完成收藏', (tester) async {
      _prepareView(tester);
      final backend = _FakeExhibitionBackend(
        events: [_eventJson(id: 1, favoriteCount: 2)],
      );
      final auth = await _auth(backend.transport, signedIn: false);
      await tester.pumpWidget(
        _host(
          auth,
          ExhibitionDetailScreen(
            exhibitionId: 1,
            initial: Exhibition.fromJson(_eventJson(id: 1, favoriteCount: 2)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('漫展详情'), findsOneWidget);
      expect(find.text('合肥夏日ACG嘉年华'), findsOneWidget);
      expect(find.textContaining('用户提交活动'), findsOneWidget);
      expect(find.textContaining('已通过平台审核'), findsOneWidget);
      expect(find.text('收藏活动 · 2 人收藏'), findsOneWidget);
      expect(find.text('账号登录'), findsNothing);

      await tester.ensureVisible(
        find.byKey(const ValueKey('exhibition-favorite')),
      );
      await tester.tap(find.byKey(const ValueKey('exhibition-favorite')));
      await tester.pumpAndSettle();
      expect(find.text('账号登录'), findsOneWidget);
      expect(
        backend.transport.requests.where(
          (r) => r.path == 'exhibitions/1/favorite',
        ),
        isEmpty,
      );

      await tester.enterText(
        find.byKey(const ValueKey('auth-account')),
        'tree@example.org',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        'password1234',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(FilledButton, '登录'));
      await tester.tap(find.widgetWithText(FilledButton, '登录'));
      await tester.pumpAndSettle();

      expect(
        backend.transport.requests.where((r) => r.path == 'auth/login').length,
        1,
      );
      expect(
        backend.transport.requests.where(
          (r) => r.path == 'exhibitions/1/favorite' && r.method == 'POST',
        ),
        hasLength(1),
      );
      expect(backend.favorites, contains(1));
      expect(find.text('已收藏 · 3 人收藏'), findsOneWidget);
      expect(find.text('账号登录'), findsNothing);
    });

    testWidgets('官方活动带官方标识，已登录用户可收藏与取消收藏', (tester) async {
      _prepareView(tester);
      final backend = _FakeExhibitionBackend(
        events: [
          _eventJson(
            id: 2,
            title: '上海冬日同人展',
            cityCode: 'shanghai',
            cityName: '上海',
            sourceType: 'official',
            organizerName: 'COSLINK 官方',
            favoriteCount: 5,
          ),
        ],
      );
      backend.favorites.add(2);
      final auth = await _auth(backend.transport, signedIn: true);
      await tester.pumpWidget(
        _host(
          auth,
          ExhibitionDetailScreen(
            exhibitionId: 2,
            initial: Exhibition.fromJson(
              _eventJson(
                id: 2,
                title: '上海冬日同人展',
                cityCode: 'shanghai',
                cityName: '上海',
                sourceType: 'official',
                organizerName: 'COSLINK 官方',
                favoriteCount: 5,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('平台官方活动'), findsOneWidget);
      expect(find.text('官方链接'), findsOneWidget);
      expect(find.text('COSLINK 官方'), findsOneWidget);
      expect(find.text('已收藏 · 5 人收藏'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('exhibition-favorite')),
      );
      await tester.tap(find.byKey(const ValueKey('exhibition-favorite')));
      await tester.pumpAndSettle();
      final deleteCall = backend.transport.requests.lastWhere(
        (r) => r.path == 'exhibitions/2/favorite',
      );
      expect(deleteCall.method, 'DELETE');
      expect(deleteCall.bearer, 'access-1');
      expect(find.text('收藏活动 · 4 人收藏'), findsOneWidget);
    });

    testWidgets('本人待审核活动展示状态提示与编辑入口，不可收藏', (tester) async {
      _prepareView(tester);
      final event = _eventJson(
        id: 6,
        title: '待审核的同城茶话会',
        state: 'pending',
        isMine: true,
        canEdit: true,
        isPublic: false,
        favoriteCount: 0,
      );
      final backend = _FakeExhibitionBackend(events: [event]);
      final auth = await _auth(backend.transport, signedIn: true);
      await tester.pumpWidget(
        _host(
          auth,
          ExhibitionDetailScreen(
            exhibitionId: 6,
            initial: Exhibition.fromJson(event),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('待审核'), findsOneWidget);
      expect(find.textContaining('活动正在审核中'), findsOneWidget);
      expect(find.text('编辑活动信息'), findsOneWidget);
      expect(find.byKey(const ValueKey('exhibition-favorite')), findsNothing);
      expect(find.textContaining('尚未公开展示'), findsOneWidget);
    });

    testWidgets('我的漫展展示驳回原因与重提入口，可切换到我的收藏', (tester) async {
      _prepareView(tester);
      final backend = _FakeExhibitionBackend(
        events: [
          _eventJson(
            id: 5,
            title: '被驳回的漫展',
            state: 'rejected',
            isMine: true,
            canEdit: true,
            isPublic: false,
            favoriteCount: 0,
            reviewReason: '缺少主办方说明',
          ),
          _eventJson(
            id: 6,
            title: '审核中的漫展',
            state: 'pending',
            isMine: true,
            canEdit: true,
            isPublic: false,
            favoriteCount: 0,
          ),
          _eventJson(id: 7, title: '我收藏的公开漫展', favoriteCount: 3),
        ],
        cities: [_cityJson('hefei', '合肥', 1)],
      );
      backend.favorites.add(7);
      final auth = await _auth(backend.transport, signedIn: true);
      await tester.pumpWidget(_host(auth, const MyExhibitionsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('我的漫展'), findsOneWidget);
      expect(find.text('我提交的'), findsOneWidget);
      expect(find.text('被驳回的漫展'), findsOneWidget);
      expect(find.text('审核中的漫展'), findsOneWidget);
      expect(find.textContaining('活动未通过审核：缺少主办方说明'), findsOneWidget);
      expect(find.text('修改并重新提交'), findsOneWidget);
      expect(find.text('继续编辑'), findsOneWidget);
      expect(find.text('我收藏的公开漫展'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey('my-exhibitions-tab-favorites')),
      );
      await tester.pumpAndSettle();
      expect(
        backend.transport.requests.where(
          (r) => r.path == 'exhibitions/favorites',
        ),
        hasLength(1),
      );
      expect(find.text('我收藏的公开漫展'), findsOneWidget);
      expect(find.text('被驳回的漫展'), findsNothing);
      expect(find.text('共 1 场收藏活动'), findsOneWidget);
    });

    testWidgets('我的页面有我的漫展入口，未登录时展示登录表单', (tester) async {
      _prepareView(tester);
      final backend = _FakeExhibitionBackend(
        events: [_eventJson(id: 1)],
        cities: [_cityJson('hefei', '合肥', 1)],
      );
      final auth = await _auth(backend.transport, signedIn: true);
      await tester.pumpWidget(
        _host(auth, const Scaffold(body: ProfileScreen())),
      );
      await tester.pumpAndSettle();
      expect(find.text('我的漫展'), findsOneWidget);
      await tester.ensureVisible(find.text('我的漫展'));
      await tester.tap(find.text('我的漫展'));
      await tester.pumpAndSettle();
      expect(find.text('我的漫展足迹'), findsOneWidget);
      expect(
        backend.transport.requests.where((r) => r.path == 'exhibitions/mine'),
        hasLength(1),
      );

      final guestBackend = _FakeExhibitionBackend(events: const []);
      final guest = await _auth(guestBackend.transport, signedIn: false);
      await tester.pumpWidget(_host(guest, const MyExhibitionsScreen()));
      await tester.pumpAndSettle();
      expect(find.text('登录后管理我的漫展'), findsOneWidget);
      expect(find.text('账号登录'), findsOneWidget);
      expect(guestBackend.transport.requests, isEmpty);
    });

    testWidgets('创建表单校验必填项；编辑保存发出 PUT 并返回', (tester) async {
      _prepareView(tester);
      final event = _eventJson(
        id: 5,
        title: '待修改的漫展',
        state: 'rejected',
        isMine: true,
        canEdit: true,
        isPublic: false,
        favoriteCount: 0,
        reviewReason: '信息不完整',
      );
      final backend = _FakeExhibitionBackend(
        events: [event],
        cities: [_cityJson('hefei', '合肥', 0), _cityJson('shanghai', '上海', 0)],
      );
      final auth = await _auth(backend.transport, signedIn: true);
      await tester.pumpWidget(_host(auth, const ExhibitionEditScreen()));
      await tester.pumpAndSettle();
      expect(find.text('提交漫展'), findsWidgets);
      await tester.ensureVisible(find.widgetWithText(FilledButton, '提交审核'));
      await tester.tap(find.widgetWithText(FilledButton, '提交审核'));
      await tester.pumpAndSettle();
      expect(find.textContaining('请填写活动名称、主办方、城市、场馆、地址和介绍'), findsOneWidget);
      expect(
        backend.transport.requests
            .where((r) => r.path == 'exhibitions')
            .where((r) => r.method == 'POST'),
        isEmpty,
      );

      await tester.pumpWidget(
        _host(
          auth,
          MaterialApp(
            theme: CoslinkTheme.light(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    key: const ValueKey('open-edit'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ExhibitionEditScreen(
                          initial: Exhibition.fromJson(event),
                        ),
                      ),
                    ),
                    child: const Text('打开编辑'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-edit')));
      await tester.pumpAndSettle();
      expect(find.text('编辑漫展'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '更新后的漫展名称');
      await tester.ensureVisible(find.widgetWithText(FilledButton, '提交审核'));
      await tester.tap(find.widgetWithText(FilledButton, '提交审核'));
      await tester.pumpAndSettle();

      expect(backend.puts, hasLength(1));
      expect(backend.puts.single.path, 'exhibitions/5');
      expect(backend.puts.single.method, 'PUT');
      expect(backend.puts.single.body?['title'], '更新后的漫展名称');
      expect(backend.puts.single.body?['city_code'], 'hefei');
      expect(backend.puts.single.bearer, 'access-1');
      expect(find.byKey(const ValueKey('open-edit')), findsOneWidget);
    });
  });
}
