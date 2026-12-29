import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_repository.dart';
import '../../core/models/service_models.dart';
import '../../core/utils/json_utils.dart';

/// 创作者侧服务管理：我的服务、创建/修改草稿、提交审核、下架与封面维护。
class ServiceOwnerRepository {
  ServiceOwnerRepository(this._auth);

  final AuthRepository _auth;

  Future<List<OwnedService>> mine() async {
    final data = await _auth.authorized('services/mine');
    return asJsonList(data['items'])
        .map(OwnedService.fromJson)
        .toList(growable: false);
  }

  Future<int> create(Map<String, dynamic> payload) async {
    final data = await _auth.authorized(
      'services',
      method: 'POST',
      body: payload,
    );
    return asInt(data['id']);
  }

  Future<String> update(int id, Map<String, dynamic> payload) async {
    final data = await _auth.authorized(
      'services/$id',
      method: 'PUT',
      body: payload,
    );
    return asString(data['status']);
  }

  Future<String> submit(int id) async {
    final data = await _auth.authorized(
      'services/$id/submit',
      method: 'POST',
      body: const <String, dynamic>{},
    );
    return asString(data['status']);
  }

  Future<String> offline(int id) async {
    final data = await _auth.authorized(
      'services/$id/offline',
      method: 'POST',
      body: const <String, dynamic>{},
    );
    return asString(data['status']);
  }

  Future<String?> uploadCover(int id, Uint8List jpeg) async {
    final data = await _auth.upload(
      'services/$id/cover',
      file: MultipartFile(field: 'image', bytes: jpeg),
    );
    return asNullableString(data['cover']);
  }

  Future<List<CasePhoto>> gallery(int id) async =>
      asJsonList((await _auth.authorized('services/$id/images'))['items'])
          .map(CasePhoto.fromJson)
          .toList();
  Future<CasePhoto> addPhoto(int id, Uint8List bytes) async =>
      CasePhoto.fromJson(
        await _auth.upload(
          'services/$id/images',
          file: MultipartFile(field: 'image', bytes: bytes),
        ),
      );
  Future<void> removePhoto(int id, int photoId) async {
    await _auth.authorized('services/$id/images/$photoId', method: 'DELETE');
  }

  Future<void> deleteCover(int id) async {
    await _auth.authorized('services/$id/cover', method: 'DELETE');
  }
}
