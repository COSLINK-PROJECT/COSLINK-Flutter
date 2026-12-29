import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_repository.dart';
import '../../core/models/exhibition_models.dart';
import '../../core/utils/json_utils.dart';

/// 漫展仓库，对应 PHP `ExhibitionController`。
/// 公开读走 `optional()`（携带有效令牌时补充收藏/本人状态，失效时降级匿名）；
/// 提交、编辑、收藏与我的列表走 `authorized()`。
class ExhibitionRepository {
  ExhibitionRepository(this._auth);

  final AuthRepository _auth;

  static const int _maxCoverBytes = 2 * 1024 * 1024;

  /// `GET /exhibitions?city=&time=&page=`；默认展示未结束（即将开始 + 进行中）活动。
  Future<ExhibitionPage> list({
    String city = '',
    String time = 'upcoming',
    int page = 1,
  }) async {
    _requirePage(page);
    if (!exhibitionTimeFilters.containsKey(time)) {
      throw ArgumentError.value(time, 'time', 'time filter is not supported');
    }
    final data = await _auth.optional(
      'exhibitions',
      query: {'city': city.trim(), 'time': time, 'page': '$page'},
    );
    return ExhibitionPage.fromJson(data);
  }

  /// `GET /exhibitions/cities`；固定城市目录（含公共活动数）。
  Future<List<ExhibitionCity>> cities() async {
    final data = await _auth.optional('exhibitions/cities');
    return asJsonList(data['items'])
        .map(ExhibitionCity.fromJson)
        .toList(growable: false);
  }

  /// `GET /exhibitions/{id}`；本人可读自己的待审核/驳回/下架活动，其他非公开活动 404。
  Future<Exhibition> detail(int id) async {
    _requirePositiveId(id, 'exhibition id');
    final data = await _auth.optional('exhibitions/$id');
    return Exhibition.fromJson(data);
  }

  /// `GET /exhibitions/mine`；当前用户提交的全部活动（含被驳回/下架与原因）。
  Future<ExhibitionPage> mine({int page = 1}) async {
    _requirePage(page);
    final data = await _auth.authorized(
      'exhibitions/mine',
      query: {'page': '$page'},
    );
    return ExhibitionPage.fromJson(data);
  }

  /// `GET /exhibitions/favorites`；当前用户收藏且当前公开展示的活动。
  Future<ExhibitionPage> favorites({int page = 1}) async {
    _requirePage(page);
    final data = await _auth.authorized(
      'exhibitions/favorites',
      query: {'page': '$page'},
    );
    return ExhibitionPage.fromJson(data);
  }

  /// `POST /exhibitions/{id}/favorite`；幂等收藏。
  Future<ExhibitionFavoriteResult> favorite(int id) async {
    _requirePositiveId(id, 'exhibition id');
    final data = await _auth.authorized(
      'exhibitions/$id/favorite',
      method: 'POST',
      body: const <String, dynamic>{},
    );
    return ExhibitionFavoriteResult.fromJson(data);
  }

  /// `DELETE /exhibitions/{id}/favorite`；幂等取消收藏。
  Future<ExhibitionFavoriteResult> unfavorite(int id) async {
    _requirePositiveId(id, 'exhibition id');
    final data = await _auth.authorized(
      'exhibitions/$id/favorite',
      method: 'DELETE',
    );
    return ExhibitionFavoriteResult.fromJson(data);
  }

  /// `POST /exhibitions`；未选封面走 JSON，选了封面走 multipart（同一请求）。
  Future<Exhibition> submit(ExhibitionDraft draft, {Uint8List? cover}) async {
    if (cover != null) _validateCover(cover);
    final Map<String, dynamic> data;
    if (cover == null) {
      data = await _auth.authorized(
        'exhibitions',
        method: 'POST',
        body: draft.toJson(),
      );
    } else {
      data = await _auth.upload(
        'exhibitions',
        fields: draft.toFields(),
        file: MultipartFile(field: 'cover', bytes: cover),
      );
    }
    return Exhibition.fromJson(data);
  }

  /// `PUT /exhibitions/{id}`；仅本人且待审核/已驳回/已下架的可编辑活动。
  Future<Exhibition> update(int id, ExhibitionDraft draft) async {
    _requirePositiveId(id, 'exhibition id');
    final data = await _auth.authorized(
      'exhibitions/$id',
      method: 'PUT',
      body: draft.toJson(),
    );
    return Exhibition.fromJson(data);
  }

  /// `POST /exhibitions/{id}/cover`；替换封面（新图重编码为 JPEG）。
  Future<Exhibition> uploadCover(int id, Uint8List cover) async {
    _requirePositiveId(id, 'exhibition id');
    _validateCover(cover);
    final data = await _auth.upload(
      'exhibitions/$id/cover',
      file: MultipartFile(field: 'cover', bytes: cover),
    );
    return Exhibition.fromJson(data);
  }

  /// `DELETE /exhibitions/{id}/cover`；移除封面。
  Future<Exhibition> removeCover(int id) async {
    _requirePositiveId(id, 'exhibition id');
    final data = await _auth.authorized(
      'exhibitions/$id/cover',
      method: 'DELETE',
    );
    return Exhibition.fromJson(data);
  }

  void _requirePage(int page) {
    if (page < 1) {
      throw ArgumentError.value(page, 'page', 'page must be positive');
    }
  }

  void _requirePositiveId(int id, String name) {
    if (id <= 0) {
      throw ArgumentError.value(id, name, '$name must be positive');
    }
  }

  void _validateCover(Uint8List cover) {
    if (cover.isEmpty || cover.length > _maxCoverBytes) {
      throw ArgumentError.value(
        cover.length,
        'cover',
        'cover must be a jpeg no larger than 2 MB',
      );
    }
  }
}

/// 便于测试与调用方捕获「未登录」场景：仓库层统一让 AuthRepository 抛出 401。
bool isUnauthorizedError(Object error) =>
    error is ApiException && error.isUnauthorized;
