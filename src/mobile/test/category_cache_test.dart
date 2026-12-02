import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ourbudget/core/config/api_config.dart';
import 'package:ourbudget/core/network/api_client.dart';
import 'package:ourbudget/features/categories/data/category_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ví dùng số dư máy chủ, đồng bộ gộp yêu cầu, giữ cache ngoại tuyến và xóa khi đăng xuất', () async {
    FlutterSecureStorage.setMockInitialValues({});
    const resource = CategoryCache.wallets;
    final api = _CategoryApi(resource)
      ..rows = [
        {'id': '4', 'name': 'Tiền mặt', 'current_balance': '10000'},
      ];
    CategoryCache open(String account) =>
        CategoryCache(api, account, () => true);
    await open('a').watch(resource).last;

    final reopened = open('a');
    api
      ..summary = Completer<void>()
      ..rows = [
        {'id': '4', 'name': 'Tiền mặt', 'current_balance': '5000'},
      ]
      ..version = 'after-transaction';
    final arrived = Completer<void>();
    final balances = <String>[];
    final stream = reopened.watch(resource).listen((items) {
      balances.add(items.single['current_balance'] as String);
      if (!arrived.isCompleted) arrived.complete();
    });
    final complete = stream.asFuture<void>();
    await arrived.future;
    final simultaneous = reopened.watch(resource).last;
    expect(balances, ['10000']);
    await Future<void>.delayed(Duration.zero);
    api.summary!.complete();
    await Future.wait([complete, simultaneous.then<void>((_) {})]);
    expect(balances, ['10000', '5000']);
    expect(api.requests, ['snapshot', 'summary', 'snapshot']);

    api.offline = true;
    expect(
      (await open('a').watch(resource).last).single['current_balance'],
      '5000',
    );
    await expectLater(
      open('b').watch(resource).last,
      throwsA(isA<ApiException>()),
    );
    await reopened.clearWallets();
    await expectLater(
      open('a').watch(resource).last,
      throwsA(isA<ApiException>()),
    );
  });

  test(
    'loại ví phát hiện đổi tên khi số lượng không đổi và bị xóa khi đăng xuất',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      const resource = CategoryCache.walletTypes;
      final api = _CategoryApi(resource);
      final cache = CategoryCache(api, 'a', () => true);
      await cache.watch(resource).last;
      await cache.watch(resource).last;
      expect(api.requests, ['snapshot']);
      api
        ..rows = [
          {'id': '4', 'name': 'Ví điện tử'},
        ]
        ..version = 'rename';
      final reopened = CategoryCache(api, 'a', () => true);
      expect(
        (await reopened.watch(resource).last).single['name'],
        'Ví điện tử',
      );
      expect(api.requests, ['snapshot', 'summary', 'snapshot']);
      await reopened.clearWallets();
      api.offline = true;
      await expectLater(
        CategoryCache(api, 'a', () => true).watch(resource).last,
        throwsA(isA<ApiException>()),
      );
    },
  );

  test('đọc cache trước khi đồng bộ, kiểm tra phiên bản và giữ dữ liệu ngoại tuyến', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final api = _CategoryApi();
    CategoryCache open(String account) =>
        CategoryCache(api, account, () => true);
    final first = open('account-a');
    await Future.wait([
      first.watch('expense').last,
      first.watch('expense').last,
    ]);
    expect(api.requests, ['snapshot']);
    expect((await first.watch('expense').last).single['name'], 'Ăn uống');
    expect(api.requests, ['snapshot']);

    final reopened = open('account-a');
    api.summary = Completer<void>();
    final arrived = Completer<void>();
    final emissions = <List<Map<String, dynamic>>>[];
    final subscription = reopened.watch('expense').listen((items) {
      emissions.add(items);
      if (!arrived.isCompleted) arrived.complete();
    });
    await arrived.future;
    expect(emissions.single.single['name'], 'Ăn uống');
    final done = subscription.asFuture<void>();
    api.summary!.complete();
    await done;
    expect(api.requests, ['snapshot', 'summary']);
    expect(emissions, hasLength(1));

    for (final (version, rows) in [
      (
        'rename',
        [
          {'id': '4', 'name': 'Ăn trưa'},
        ],
      ),
      (
        'add',
        [
          {'id': '4', 'name': 'Ăn trưa'},
          {'id': '5', 'name': 'Đi lại'},
        ],
      ),
      (
        'delete',
        [
          {'id': '5', 'name': 'Đi lại'},
        ],
      ),
    ]) {
      api.version = version;
      api.rows = rows;
      await reopened.invalidate('expense');
      expect(await reopened.watch('expense').last, rows);
      expect(api.requests.sublist(api.requests.length - 2), [
        'summary',
        'snapshot',
      ]);
    }
    api.offline = true;
    expect(await open('account-a').watch('expense').last, api.rows);
    await expectLater(
      open('account-b').watch('expense').last,
      throwsA(isA<ApiException>()),
    );
  });
}

class _CategoryApi extends ApiClient {
  _CategoryApi([this.resource = 'categories'])
    : super(const ApiConfig(baseUrl: 'https://example.invalid'));

  final String resource;
  final requests = <String>[];
  List<Map<String, dynamic>> rows = [
    {'id': '4', 'name': 'Ăn uống'},
  ];
  String version = 'first';
  bool offline = false;
  Completer<void>? summary;

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String> query = const {},
  }) async {
    expect(path, resource);
    expect(query['type'], resource == 'categories' ? 'expense' : null);
    final mode = query['sync']!;
    requests.add(mode);
    if (offline) {
      throw const ApiException(0, 'network_unavailable', 'Mất kết nối');
    }
    if (mode == 'summary') await summary?.future;
    return {
      'version': version,
      'count': rows.length,
      if (mode == 'snapshot') 'items': rows,
    };
  }
}
