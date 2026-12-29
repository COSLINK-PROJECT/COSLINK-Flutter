import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/community_models.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.requestId});

  final String message;
  final String? requestId;

  @override
  String toString() => message;
}

class _TransportException implements Exception {
  const _TransportException(this.message);

  final String message;
}

class HealthStatus {
  const HealthStatus({
    required this.service,
    required this.status,
    required this.requestId,
    required this.baseUrl,
  });

  final String service;
  final String status;
  final String? requestId;
  final String baseUrl;

  bool get isHealthy => status.toLowerCase() == 'ok';
}

class ApiClient {
  ApiClient({List<String>? baseUrls, this.timeout = const Duration(seconds: 6)})
    : baseUrls = baseUrls ?? _defaultBaseUrls();

  static const String configuredBaseUrl = String.fromEnvironment(
    'COSLINK_API_BASE',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  static List<String> _defaultBaseUrls() {
    const loopback = 'http://127.0.0.1:8000/api/v1';
    final urls = <String>[configuredBaseUrl];
    if (configuredBaseUrl != loopback) urls.add(loopback);
    return urls;
  }

  final List<String> baseUrls;
  final Duration timeout;
  String? _activeBaseUrl;

  String get baseUrl => _activeBaseUrl ?? baseUrls.first;

  bool get isUsingFallback =>
      _activeBaseUrl != null && _activeBaseUrl != baseUrls.first;

  Future<HealthStatus> fetchHealth() async {
    final envelope = await _getEnvelope('/health');
    final data = _dataAsMap(envelope);
    return HealthStatus(
      service: (data['service'] ?? 'coslink-api').toString(),
      status: (data['status'] ?? 'unknown').toString(),
      requestId: _requestId(envelope),
      baseUrl: baseUrl,
    );
  }

  Future<CommunityPostPage> fetchPosts({int page = 1}) async {
    final envelope = await _getEnvelope(
      '/community/posts',
      query: {'page': '$page'},
    );
    return CommunityPostPage.fromJson(_dataAsMap(envelope), page);
  }

  Future<CommunityPost> fetchPost(int id) async {
    final envelope = await _getEnvelope('/community/posts/$id');
    return CommunityPost.fromJson(_dataAsMap(envelope));
  }

  Future<CommunityCommentPage> fetchComments(int postId, {int page = 1}) async {
    final envelope = await _getEnvelope(
      '/community/posts/$postId/comments',
      query: {'page': '$page'},
    );
    return CommunityCommentPage.fromJson(_dataAsMap(envelope), page);
  }

  Future<Map<String, dynamic>> _getEnvelope(
    String path, {
    Map<String, String>? query,
  }) async {
    final orderedBases = <String>[
      ?_activeBaseUrl,
      ...baseUrls.where((url) => url != _activeBaseUrl),
    ];

    final failures = <String>[];
    for (final base in orderedBases) {
      try {
        final envelope = await _getFromBase(base, path, query: query);
        _activeBaseUrl = base;
        return envelope;
      } on _TransportException catch (error) {
        failures.add('$base（${error.message}）');
      }
    }

    throw ApiException('无法连接本地 PHP API：${failures.join('；')}');
  }

  Future<Map<String, dynamic>> _getFromBase(
    String base,
    String path, {
    Map<String, String>? query,
  }) async {
    final uri = Uri.parse('$base$path').replace(queryParameters: query);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      ..idleTimeout = const Duration(seconds: 5);

    try {
      final request = await client.getUrl(uri).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(timeout);
      final body = await utf8.decoder.bind(response).join().timeout(timeout);

      Object? decoded;
      if (body.trim().isNotEmpty) {
        try {
          decoded = jsonDecode(body);
        } on FormatException {
          throw ApiException('接口返回的不是有效 JSON（HTTP ${response.statusCode}）');
        }
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded is Map ? decoded['message']?.toString() : null;
        throw ApiException(
          message?.isNotEmpty == true
              ? message!
              : '接口请求失败（HTTP ${response.statusCode}）',
          requestId: decoded is Map ? _requestId(decoded) : null,
        );
      }

      if (decoded is! Map) {
        throw const ApiException('接口返回格式异常：缺少 JSON 对象');
      }

      final envelope = Map<String, dynamic>.from(decoded);
      final code = envelope['code'];
      final numericCode = code is num ? code.toInt() : int.tryParse('$code');
      if (numericCode != 0) {
        throw ApiException(
          (envelope['message'] ?? '接口返回业务错误').toString(),
          requestId: _requestId(envelope),
        );
      }
      return envelope;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const _TransportException('请求超时');
    } on SocketException {
      throw const _TransportException('连接被拒绝或网络不可达');
    } on HandshakeException {
      throw const _TransportException('TLS 握手失败');
    } on HttpException {
      throw const _TransportException('HTTP 连接中断');
    } catch (error) {
      throw _TransportException('未知网络错误：$error');
    } finally {
      client.close(force: true);
    }
  }

  static Map<String, dynamic> _dataAsMap(Map<String, dynamic> envelope) {
    final data = envelope['data'];
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const ApiException('接口返回格式异常：data 不是对象');
  }

  static String? _requestId(Map<dynamic, dynamic> envelope) {
    final value = envelope['request_id']?.toString();
    if (value == null || value.isEmpty || value == 'null') return null;
    return value;
  }
}
