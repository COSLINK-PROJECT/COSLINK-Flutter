import 'dart:async';

import 'package:coslink_flutter/core/api/api_client.dart';

/// 一次被 `FakeTransport` 记录的调用。
class FakeRequest {
  FakeRequest({
    required this.method,
    required this.path,
    this.body,
    this.bearer,
    this.headers = const {},
    this.query,
    this.form,
  });

  final String method;
  final String path;
  final Map<String, dynamic>? body;
  final String? bearer;
  final Map<String, String> headers;
  final Map<String, String>? query;
  final MultipartForm? form;

  @override
  String toString() => '$method $path query=$query body=$body bearer=$bearer';
}

/// 进程内传输替身：handler 返回完整响应信封 `{code, data, ...}`，或直接抛异常模拟失败。
class FakeTransport implements ApiTransport {
  FakeTransport(
    this.handler, {
    this.baseUrls = const ['http://fake.local/api/v1'],
  });

  final FutureOr<Map<String, dynamic>> Function(FakeRequest request) handler;

  @override
  final List<String> baseUrls;

  final List<FakeRequest> requests = [];

  @override
  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? bearer,
    Map<String, String> headers = const {},
    Map<String, String>? query,
    Duration? timeout,
  }) async {
    final call = FakeRequest(
      method: method.toUpperCase(),
      path: path,
      body: body,
      bearer: bearer,
      headers: headers,
      query: query,
    );
    requests.add(call);
    return await handler(call);
  }

  @override
  Future<Map<String, dynamic>> upload(
    String path,
    MultipartForm form, {
    String? bearer,
    Map<String, String> headers = const {},
  }) async {
    final call = FakeRequest(
      method: 'POST',
      path: path,
      bearer: bearer,
      headers: headers,
      form: form,
    );
    requests.add(call);
    return await handler(call);
  }
}

/// 构造一个成功信封。
Map<String, dynamic> envelope(
  Object? data, {
  int code = 0,
  String message = 'success',
}) => {
  'code': code,
  'message': message,
  'data': data,
  'request_id': 'req_test',
};

/// 构造一个失败异常（模拟服务端非 2xx 或业务错误）。
ApiException apiFailure(int status, String message) =>
    ApiException(message, status: status);
