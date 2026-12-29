import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../utils/json_utils.dart';

/// 业务 / HTTP 错误：`status` 为 HTTP 状态码（可空），`message` 为服务端中文提示。
class ApiException implements Exception {
  const ApiException(this.message, {this.status, this.requestId});

  final String message;
  final int? status;
  final String? requestId;

  bool get isUnauthorized => status == 401;

  @override
  String toString() => message;
}

/// 尚未配置 API 地址（release 构建未通过 --dart-define 指定时）。
class ApiNotConfigured implements Exception {
  const ApiNotConfigured();

  @override
  String toString() => '尚未配置服务地址';
}

/// 传输层失败：连接被拒绝、断网、TLS、超时等。
class TransportException implements Exception {
  const TransportException(this.message, {this.isTimeout = false});

  final String message;
  final bool isTimeout;

  @override
  String toString() => message;
}

/// 统一的错误文案映射，与 Android 端 `failureMessage` 对齐。
String failureMessage(Object error) {
  if (error is ApiException) return error.message;
  if (error is ApiNotConfigured) return '尚未配置服务地址';
  if (error is TransportException) {
    return error.isTimeout ? '连接超时，请稍后重试' : '无法连接服务器，请检查网络';
  }
  if (error is TimeoutException) return '连接超时，请稍后重试';
  if (error is SocketException ||
      error is HttpException ||
      error is HandshakeException) {
    return '无法连接服务器，请检查网络';
  }
  if (error is FormatException || error is TypeError) return '服务数据异常，请稍后重试';
  return '操作失败，请稍后重试';
}

/// 服务端统一响应信封 `{code, message, data, request_id}`；`request` 返回完整信封。
Map<String, dynamic> dataOf(Map<String, dynamic> envelope) {
  final data = envelope['data'];
  if (data is Map<String, dynamic>) return data;
  if (data is Map) return Map<String, dynamic>.from(data);
  throw const ApiException('服务返回的数据异常，请稍后重试');
}

String? requestIdOf(Map<dynamic, dynamic> envelope) {
  final value = envelope['request_id']?.toString();
  if (value == null || value.isEmpty || value == 'null') return null;
  return value;
}

/// 不可变的上传文件描述：401 重放时复用同一份字节，不再打开选择器。
class MultipartFile {
  const MultipartFile({
    required this.field,
    required this.bytes,
    this.filename = 'image.jpg',
    this.contentType = 'image/jpeg',
  });

  final String field;
  final Uint8List bytes;
  final String filename;
  final String contentType;
}

/// multipart/form-data 表单：普通字段按插入顺序输出，随后依次输出旧 file 和 files。
class MultipartForm {
  const MultipartForm({
    this.fields = const {},
    this.file,
    this.files = const [],
  });

  final Map<String, String> fields;
  final MultipartFile? file;
  final List<MultipartFile> files;

  ({Uint8List bytes, String contentType}) build() {
    final boundary =
        'coslink-${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}-'
        '${Random().nextInt(0x7fffffff).toRadixString(16)}';
    final buffer = BytesBuilder(copy: false);

    void writeText(String text) => buffer.add(utf8.encode(text));

    void writeField(String name, String value) {
      writeText(
        '--$boundary\r\n'
        'Content-Disposition: form-data; name="$name"\r\n\r\n',
      );
      writeText(value);
      writeText('\r\n');
    }

    fields.forEach(writeField);
    for (final upload in [?file, ...files]) {
      final filename = upload.filename.replaceAll(RegExp(r'["\r\n]'), '_');
      writeText(
        '--$boundary\r\n'
        'Content-Disposition: form-data; name="${upload.field}"; '
        'filename="$filename"\r\n'
        'Content-Type: ${upload.contentType}\r\n\r\n',
      );
      buffer.add(upload.bytes);
      writeText('\r\n');
    }
    writeText('--$boundary--\r\n');
    return (
      bytes: buffer.takeBytes(),
      contentType: 'multipart/form-data; boundary=$boundary',
    );
  }
}

/// 网络传输抽象：便于用替身测试仓库与 AuthRepository。
abstract class ApiTransport {
  List<String> get baseUrls;

  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? bearer,
    Map<String, String> headers = const {},
    Map<String, String>? query,
    Duration? timeout,
  });

  Future<Map<String, dynamic>> upload(
    String path,
    MultipartForm form, {
    String? bearer,
    Map<String, String> headers = const {},
  });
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

/// 基于 `dart:io HttpClient` 的 JSON + multipart 传输。
///
/// 开发环境会按顺序尝试多个 API 地址（既有行为：模拟器 10.0.2.2 失败时回退 127.0.0.1），
/// 只有传输层错误才切换地址；HTTP 业务错误直接抛出并保留服务端 message。
class HttpApi implements ApiTransport {
  HttpApi({List<String>? baseUrls, this.timeout = const Duration(seconds: 12)})
    : baseUrls = baseUrls ?? defaultBaseUrls();

  static const String configuredBaseUrl = String.fromEnvironment(
    'COSLINK_API_BASE',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  static List<String> defaultBaseUrls() {
    const loopback = 'http://127.0.0.1:8000/api/v1';
    final configured = configuredBaseUrl.trim();
    if (configured.isEmpty) return const <String>[];
    final urls = <String>[configured.replaceAll(RegExp(r'/+$'), '')];
    if (configured != loopback) urls.add(loopback);
    return urls;
  }

  @override
  final List<String> baseUrls;

  final Duration timeout;
  String? _activeBaseUrl;

  String get baseUrl =>
      _activeBaseUrl ?? (baseUrls.isEmpty ? '' : baseUrls.first);

  bool get isUsingFallback =>
      _activeBaseUrl != null && _activeBaseUrl != baseUrls.first;

  Future<HealthStatus> fetchHealth() async {
    final envelope = await request(
      'GET',
      'health',
      timeout: const Duration(seconds: 4),
    );
    final data = dataOf(envelope);
    final service = asString(data['service'], fallback: 'coslink-api');
    final status = asString(data['status'], fallback: 'unknown');
    if (service != 'coslink-api' || status != 'ok') {
      throw const ApiException('服务返回的数据异常，请稍后重试');
    }
    return HealthStatus(
      service: service,
      status: status,
      requestId: requestIdOf(envelope),
      baseUrl: baseUrl,
    );
  }

  @override
  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? bearer,
    Map<String, String> headers = const {},
    Map<String, String>? query,
    Duration? timeout,
  }) {
    final jsonBody = body == null ? null : utf8.encode(jsonEncode(body));
    return _send(
      method: method,
      path: path,
      bytes: jsonBody,
      contentType: jsonBody == null ? null : 'application/json; charset=utf-8',
      bearer: bearer,
      headers: headers,
      query: query,
      timeout: timeout ?? this.timeout,
    );
  }

  @override
  Future<Map<String, dynamic>> upload(
    String path,
    MultipartForm form, {
    String? bearer,
    Map<String, String> headers = const {},
  }) {
    final payload = form.build();
    return _send(
      method: 'POST',
      path: path,
      bytes: payload.bytes,
      contentType: payload.contentType,
      bearer: bearer,
      headers: headers,
      query: null,
      timeout: timeout,
    );
  }

  Future<Map<String, dynamic>> _send({
    required String method,
    required String path,
    required List<int>? bytes,
    required String? contentType,
    required String? bearer,
    required Map<String, String> headers,
    required Map<String, String>? query,
    required Duration timeout,
  }) async {
    if (baseUrls.isEmpty) throw const ApiNotConfigured();
    final ordered = <String>[
      ?_activeBaseUrl,
      ...baseUrls.where((url) => url != _activeBaseUrl),
    ];
    final failures = <String>[];
    var everyTimeout = true;
    for (final base in ordered) {
      try {
        final envelope = await _execute(
          base: base,
          method: method,
          path: path,
          bytes: bytes,
          contentType: contentType,
          bearer: bearer,
          headers: headers,
          query: query,
          timeout: timeout,
        );
        _activeBaseUrl = base;
        return envelope;
      } on TransportException catch (error) {
        failures.add('$base（${error.message}）');
        everyTimeout = everyTimeout && error.isTimeout;
      } on ApiException {
        _activeBaseUrl = base;
        rethrow;
      }
    }
    throw TransportException(
      '无法连接本地 PHP API：${failures.join('；')}',
      isTimeout: failures.isNotEmpty && everyTimeout,
    );
  }

  Future<Map<String, dynamic>> _execute({
    required String base,
    required String method,
    required String path,
    required List<int>? bytes,
    required String? contentType,
    required String? bearer,
    required Map<String, String> headers,
    required Map<String, String>? query,
    required Duration timeout,
  }) async {
    var uri = Uri.parse(
      '$base/${path.startsWith('/') ? path.substring(1) : path}',
    );
    if (query != null && query.isNotEmpty) {
      uri = uri.replace(queryParameters: {...uri.queryParameters, ...query});
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      ..idleTimeout = const Duration(seconds: 5);
    try {
      final request = await client
          .openUrl(method.toUpperCase(), uri)
          .timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set('X-Platform', 'android');
      if (bearer != null && bearer.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearer');
      }
      headers.forEach((name, value) {
        request.headers.set(name, value);
      });
      if (bytes != null) {
        if (contentType != null) {
          request.headers.set(HttpHeaders.contentTypeHeader, contentType);
        }
        request.contentLength = bytes.length;
        request.add(bytes);
      }
      final response = await request.close().timeout(timeout);
      final text = await utf8.decoder.bind(response).join().timeout(timeout);
      final status = response.statusCode;

      Object? decoded;
      if (text.trim().isNotEmpty) {
        try {
          decoded = jsonDecode(text);
        } on FormatException {
          decoded = null;
        }
      }

      if (status == 429) {
        throw const ApiException('操作过于频繁，请稍后再试', status: 429);
      }
      if (status < 200 || status >= 300) {
        final message = decoded is Map ? decoded['message']?.toString() : null;
        throw ApiException(
          message != null && message.isNotEmpty ? message : '服务暂不可用（$status）',
          status: status,
          requestId: decoded is Map ? requestIdOf(decoded) : null,
        );
      }
      if (decoded is! Map) {
        throw const ApiException('服务返回的数据异常，请稍后重试');
      }
      final envelope = Map<String, dynamic>.from(decoded);
      final code = envelope['code'];
      final numericCode = code is num ? code.toInt() : int.tryParse('$code');
      if (numericCode != 0) {
        throw ApiException(
          asString(envelope['message'], fallback: '接口返回业务错误'),
          status: status,
          requestId: requestIdOf(envelope),
        );
      }
      return envelope;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const TransportException('请求超时', isTimeout: true);
    } on SocketException {
      throw const TransportException('连接被拒绝或网络不可达');
    } on HandshakeException {
      throw const TransportException('TLS 握手失败');
    } on HttpException {
      throw const TransportException('HTTP 连接中断');
    } catch (error) {
      throw TransportException('未知网络错误：$error');
    } finally {
      client.close(force: true);
    }
  }
}
