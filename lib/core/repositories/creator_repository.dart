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

  Future<void> submit(Map<String, String> fields, Uint8List jpeg) async {
    await _auth.upload(
      'creators/apply',
      fields: fields,
      file: MultipartFile(field: 'evidence', bytes: jpeg),
    );
  }
}
