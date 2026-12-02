import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ourbudget/core/config/api_config.dart';
import 'package:ourbudget/core/network/api_client.dart';

void main() {
  test('GET thử lại một lần khi máy chủ Render khởi động chậm', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var requests = 0;
    server.listen((request) async {
      requests++;
      if (requests == 1) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      try {
        request.response.headers.contentType = ContentType.json;
        request.response.write('{"data":{"items":[]},"meta":{}}');
        await request.response.close();
      } catch (_) {
        // The client already timed out and closed the first connection.
      }
    });
    final client = ApiClient(
      ApiConfig(baseUrl: 'http://127.0.0.1:${server.port}'),
      connectTimeout: const Duration(seconds: 1),
      responseTimeout: const Duration(milliseconds: 100),
    );

    final data = await client.get('health');

    expect(data['items'], isEmpty);
    expect(requests, 2);
  });

  test('POST không thử lại để tránh tạo giao dịch trùng', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var requests = 0;
    server.listen((request) async {
      requests++;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      try {
        request.response.headers.contentType = ContentType.json;
        request.response.write('{"data":{},"meta":{}}');
        await request.response.close();
      } catch (_) {
        // The client already timed out and closed the connection.
      }
    });
    final client = ApiClient(
      ApiConfig(baseUrl: 'http://127.0.0.1:${server.port}'),
      connectTimeout: const Duration(seconds: 1),
      responseTimeout: const Duration(milliseconds: 100),
    );

    await expectLater(
      client.send('POST', 'wallets', body: {'name': 'QA'}),
      throwsA(
        isA<ApiException>().having(
          (error) => error.code,
          'code',
          'network_unavailable',
        ),
      ),
    );
    expect(requests, 1);
  });
}
