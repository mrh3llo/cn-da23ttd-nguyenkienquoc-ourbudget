import 'dart:convert';
import 'dart:io';

import '../config/api_config.dart';

class ApiException implements Exception {
  const ApiException(
    this.status,
    this.code,
    this.message, [
    this.fields = const {},
  ]);
  final int status;
  final String code;
  final String message;
  final Map<String, dynamic> fields;
}

class ApiClient {
  ApiClient(this.config);
  final ApiConfig config;
  String? Function()? sessionToken;
  void Function(String token)? onExpired;

  Future<Map<String, dynamic>> send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    String? explicitToken,
    Map<String, String>? headers,
  }) async {
    final json = await _send(
      method,
      path,
      body: body,
      authenticated: authenticated,
      explicitToken: explicitToken,
      headers: headers,
    );
    return _objectData(json);
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String> query = const {},
  }) async => _objectData(await _send('GET', path, query: query));

  Map<String, dynamic> _objectData(Map<String, dynamic> json) {
    final data = json['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        0,
        'invalid_response',
        'Phản hồi từ máy chủ không hợp lệ.',
      );
    }
    return data;
  }

  Future<List<Map<String, dynamic>>> list(
    String path, {
    Map<String, String> query = const {},
  }) async {
    final rows = <Map<String, dynamic>>[];
    for (var page = 1; ; page++) {
      final result = await listPage(path, query: query, page: page, size: 100);
      rows.addAll(result.rows);
      if (!result.hasMore) return rows;
    }
  }

  Future<({List<Map<String, dynamic>> rows, bool hasMore})> listPage(
    String path, {
    Map<String, String> query = const {},
    required int page,
    int size = 20,
  }) async {
    final json = await _send(
      'GET',
      path,
      query: {...query, 'page': '$page', 'page_size': '$size'},
    );
    return (
      rows: (json['data'] as List).cast<Map<String, dynamic>>(),
      hasMore: json['meta']['has_more'] == true,
    );
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    String? explicitToken,
    Map<String, String>? query,
    Map<String, String>? headers,
  }) async {
    final token =
        explicitToken ?? (authenticated ? sessionToken?.call() : null);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.openUrl(
        method,
        config.endpoint(path.split('/')).replace(queryParameters: query),
      );
      request.headers.contentType = ContentType.json;
      if (headers != null) {
        for (final entry in headers.entries) {
          request.headers.set(entry.key, entry.value);
        }
      }
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final raw = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 15));
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) throw const FormatException();
      if (response.statusCode >= 400) {
        final error = json['error'];
        if (error is! Map<String, dynamic> ||
            error['code'] is! String ||
            error['message'] is! String ||
            error['fields'] is! Map<String, dynamic>) {
          throw const FormatException();
        }
        if (response.statusCode == 401 &&
            error['code'] == 'unauthenticated' &&
            token != null) {
          onExpired?.call(token);
        }
        throw ApiException(
          response.statusCode,
          error['code'] as String,
          error['message'] as String,
          Map<String, dynamic>.from(error['fields'] as Map),
        );
      }
      return json;
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        0,
        'network_unavailable',
        'Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.',
      );
    } finally {
      client.close(force: true);
    }
  }
}
