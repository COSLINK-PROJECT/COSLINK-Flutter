import 'dart:typed_data';

import '../api/api_client.dart';
import '../auth/auth_repository.dart';
import '../models/creator_models.dart';
import '../utils/json_utils.dart';

/// 创作者入驻仓库：读取申请记录 / 公开主页列表，提交申请（multipart + 作品图）。
class CreatorRepository {
  CreatorRepository(this._auth);

  final AuthRepository _auth;

  Future<CreatorHistory> mine() async {
    final data = await _auth.authorized('creators/me');
    final applications = asJsonList(data['applications'])
        .map(ApplicationRecord.fromJson)
        .toList(growable: false);
    final profiles = asJsonList(data['profiles'])
        .map(Creator.fromJson)
        .toList(growable: false);
    return CreatorHistory(records: applications, profiles: profiles);
  }

  /// 公开搜索已认证创作者：按身份与城市筛选，每页 20 位。
  Future<CreatorPage> search({
    String type = '',
    String city = '',
    int page = 1,
  }) async {
    final envelope = await _auth.transport.request(
      'GET',
      'creators',
      query: {'type': type, 'city': city.trim(), 'page': '$page'},
    );
    final data = dataOf(envelope);
    return CreatorPage(
      total: asInt(data['total']),
      items: asJsonList(data['items'])
          .map(Creator.fromJson)
          .toList(growable: false),
    );
  }

  /// 当前创作者收到的全部评价（含已隐藏与隐藏原因）。
  Future<CreatorReviewPage> receivedReviews({int page = 1}) async {
    final data = await _auth.authorized(
      'creators/me/reviews',
      query: {'page': '$page'},
    );
    return CreatorReviewPage.fromJson(data);
  }

  Future<void> submit(Map<String, String> fields, Uint8List jpeg) async {
    await _auth.upload(
      'creators/apply',
      fields: fields,
      file: MultipartFile(field: 'evidence', bytes: jpeg),
    );
  }

  /// 修改本人已通过审核的创作者资料（展示名、城市、介绍、服务标题与参考起价）。
  Future<Creator> updateProfile({
    required int profileId,
    required String displayName,
    required String serviceCity,
    required String introduction,
    required String serviceTitle,
    int? priceFen,
  }) async {
    final data = await _auth.authorized(
      'creators/me',
      method: 'PUT',
      body: {
        'creator_profile_id': profileId,
        'display_name': displayName.trim(),
        'service_city': serviceCity.trim(),
        'introduction': introduction.trim(),
        'service_title': serviceTitle.trim(),
        'price_fen': priceFen,
      },
    );
    return Creator.fromJson(asJsonMap(data['profile']));
  }
}
