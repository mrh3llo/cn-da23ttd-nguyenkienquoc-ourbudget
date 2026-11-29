import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ourbudget/app/ourbudget_app.dart';
import 'package:ourbudget/core/config/api_config.dart';
import 'package:ourbudget/core/network/api_client.dart';
import 'package:ourbudget/features/transactions/data/transaction_repository.dart';

void main() {
  testWidgets('chuyển ví từ biểu mẫu và thấy hướng chuyển trong lịch sử', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const OurBudgetApp(demo: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ghi giao dịch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chuyển ví'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('transaction-amount')),
      '20000',
    );
    final destination = find.widgetWithText(
      DropdownButtonFormField<String>,
      'Ví đích',
    );
    await tester.ensureVisible(destination);
    await tester.tap(destination);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ngân hàng').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Lưu giao dịch'));
    await tester.tap(find.text('Lưu giao dịch'));
    await tester.pumpAndSettle();
    expect(find.text('5.420.000 đ'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tiền mặt → Ngân hàng'), findsOneWidget);
  });
  testWidgets('gửi lại bản nháp đã khóa với cùng khóa và thời điểm', (
    tester,
  ) async {
    final repository = _LoseSaveResponse();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      OurBudgetApp(demo: true, createRepository: () => repository),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ghi giao dịch'));
    await tester.pumpAndSettle();
    final amount = find.byKey(const Key('transaction-amount'));
    await tester.enterText(amount, '25000');
    expect(find.widgetWithText(FilterChip, 'Mua sắm'), findsNothing);
    await tester.tap(find.text('Thu nhập'));
    await tester.pumpAndSettle();
    expect(find.byType(FilterChip), findsNothing);
    await tester.tap(find.text('Chi tiêu'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Ăn uống'));
    await tester.ensureVisible(find.text('Lưu giao dịch'));
    await tester.tap(find.text('Lưu giao dịch'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(amount).controller?.text, '25.000');
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: amount, matching: find.byType(TextField)),
          )
          .enabled,
      isFalse,
    );
    await tester.ensureVisible(find.text('Thử lại'));
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(repository.requests, hasLength(2));
    expect(repository.requests.first.key, isNotEmpty);
    expect(repository.requests.first.categoryId, '42');
    expect(repository.requests.first, repository.requests.last);
    expect(find.text('5.395.000 đ'), findsOneWidget);
  });

  testWidgets('Lịch sử bỏ phản hồi cũ và gộp trang theo ID', (tester) async {
    final repository = _DelayedHistory();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      OurBudgetApp(demo: true, createRepository: () => repository),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pump();
    final search = find.byType(TextField);
    await tester.enterText(search, 'cũ');
    await tester.pump();
    await tester.enterText(search, 'mới');
    await tester.pump();
    final entries = (await repository.load()).entries;
    repository.pending[('mới', 1)]!.complete((
      entries: [entries[0]],
      hasMore: true,
    ));
    await tester.pump();
    repository.pending[('cũ', 1)]!.complete((
      entries: [entries[2]],
      hasMore: false,
    ));
    repository.pending[('', 1)]!.complete((
      entries: <TransactionEntry>[],
      hasMore: false,
    ));
    await tester.pump();
    expect(find.text(entries[2].category), findsNothing);
    await tester.tap(find.text('Tải thêm giao dịch'));
    await tester.pump();
    repository.pending[('mới', 2)]!.complete((
      entries: entries.take(2).toList(),
      hasMore: false,
    ));
    await tester.pump();
    expect(find.text(entries[0].category), findsOneWidget);
    expect(find.text(entries[1].category), findsOneWidget);
  });

  testWidgets('giữ bộ lọc và lưu giao dịch từ tab Lịch sử', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const OurBudgetApp(demo: true));
    await tester.pumpAndSettle();
    expect(find.text('5.420.000 đ'), findsOneWidget);

    await tester.tap(find.text('Xem tất cả'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'Tất cả ví'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Tất cả ví'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiền mặt').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Áp dụng bộ lọc'));
    await tester.pumpAndSettle();
    expect(find.text('Lương'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ActionChip, 'Tiền mặt'), findsOneWidget);

    await tester.tap(find.byTooltip('Ghi giao dịch'));
    await tester.pumpAndSettle();
    expect(find.text('Tiền mặt · Mặc định'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Giao dịch mới'), findsNothing);
    expect(find.widgetWithText(ActionChip, 'Tiền mặt'), findsOneWidget);

    await tester.tap(find.byTooltip('Ghi giao dịch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu giao dịch'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập số tiền lớn hơn 0 đ.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('transaction-amount')),
      '25000',
    );
    expect(find.text('25.000'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Ăn uống'));
    await tester.ensureVisible(find.text('Lưu giao dịch'));
    await tester.tap(find.text('Lưu giao dịch'));
    await tester.pumpAndSettle();
    expect(find.text('−25.000 đ'), findsWidgets);
    expect(find.widgetWithText(ActionChip, 'Tiền mặt'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tab-0')));
    await tester.pumpAndSettle();
    expect(find.text('5.395.000 đ'), findsOneWidget);
  });

  testWidgets('tải lại sau lỗi và phân biệt dữ liệu rỗng', (tester) async {
    await tester.pumpWidget(
      OurBudgetApp(demo: true, createRepository: _FailThenEmpty.new),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Không thể tải dữ liệu. Hãy thử lại.'), findsOneWidget);
    await tester.tap(find.text('Tải lại'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có giao dịch.'), findsOneWidget);
  });

  testWidgets('giữ bản nháp khoản thu sau lỗi lưu và cho thử lại', (
    tester,
  ) async {
    await tester.pumpWidget(
      OurBudgetApp(demo: true, createRepository: _FailFirstSave.new),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ghi giao dịch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thu nhập'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilterChip, 'Ăn uống'), findsNothing);
    await tester.tap(find.widgetWithText(FilterChip, 'Thưởng'));
    await tester.enterText(
      find.byKey(const Key('transaction-amount')),
      '50000',
    );
    final save = find.text('Lưu giao dịch');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.text('Chưa lưu được giao dịch. Vui lòng thử lại.'),
      findsOneWidget,
    );
    expect(find.text('50.000'), findsOneWidget);
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Thưởng'))
          .selected,
      isTrue,
    );

    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Giao dịch mới'), findsNothing);
    expect(find.text('5.470.000 đ'), findsOneWidget);
  });

  testWidgets('cổng phiên đặt lại tab và dữ liệu của phiên thử', (
    tester,
  ) async {
    var created = 0;
    await tester.pumpWidget(
      OurBudgetApp(
        demo: true,
        createRepository: () {
          created++;
          return FakeTransactionRepository();
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thoát phiên thử nghiệm'));
    await tester.pumpAndSettle();
    expect(find.text('Mở bản thử nghiệm'), findsOneWidget);
    await tester.tap(find.text('Mở bản thử nghiệm'));
    await tester.pumpAndSettle();
    expect(find.text('5.420.000 đ'), findsOneWidget);
    expect(created, 2);
  });

  testWidgets('biểu mẫu cuộn được trên màn hình hẹp với chữ lớn và bàn phím', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const OurBudgetApp(demo: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ghi giao dịch'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();

    final save = find.text('Lưu giao dịch');
    final form = find.byType(SingleChildScrollView).last;
    await tester.dragUntilVisible(save, form, const Offset(0, -100));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Nhập số tiền lớn hơn 0 đ.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FailFirstSave extends FakeTransactionRepository {
  var _attempts = 0;

  @override
  Future<Ledger> create({
    String? destinationWalletId,
    String? categoryId,
    String? idempotencyKey,
    required String category,
    required String walletId,
    required BigInt amount,
    required DateTime occurredAt,
    required String note,
  }) async {
    if (_attempts++ == 0) throw const FormatException();
    return super.create(
      destinationWalletId: destinationWalletId,
      category: category,
      walletId: walletId,
      amount: amount,
      occurredAt: occurredAt,
      note: note,
    );
  }
}

class _LoseSaveResponse extends FakeTransactionRepository {
  final requests =
      <
        ({
          String? key,
          DateTime time,
          BigInt amount,
          String category,
          String? categoryId,
        })
      >[];
  Ledger? _confirmed;

  @override
  Future<List<FinanceCategory>> categories(TransactionKind kind) =>
      HttpTransactionRepository(_QuickCategoryApi()).categories(kind);

  @override
  Future<Ledger> create({
    String? destinationWalletId,
    String? categoryId,
    String? idempotencyKey,
    required String category,
    required String walletId,
    required BigInt amount,
    required DateTime occurredAt,
    required String note,
  }) async {
    requests.add((
      key: idempotencyKey,
      time: occurredAt,
      amount: amount,
      category: category,
      categoryId: categoryId,
    ));
    if (_confirmed case final confirmed?) return confirmed;
    _confirmed = await super.create(
      category: category,
      walletId: walletId,
      amount: amount,
      occurredAt: occurredAt,
      note: note,
    );
    throw const ApiException(0, 'network_unavailable', 'Mất kết nối');
  }
}

class _QuickCategoryApi extends ApiClient {
  _QuickCategoryApi()
    : super(const ApiConfig(baseUrl: 'https://example.invalid'));

  @override
  Future<List<Map<String, dynamic>>> list(
    String path, {
    Map<String, String> query = const {},
  }) async {
    expect(path, 'categories');
    expect(query.keys, ['type']);
    return [
      if (query['type'] == 'expense') {'id': '42', 'name': 'Ăn uống'},
    ];
  }
}

class _DelayedHistory extends FakeTransactionRepository {
  final pending = <(String, int), Completer<HistoryPageData>>{};

  @override
  Future<HistoryPageData> history(HistoryFilter filter, int page) =>
      (pending[(filter.search, page)] = Completer<HistoryPageData>()).future;
}

class _FailThenEmpty extends FakeTransactionRepository {
  var _attempts = 0;

  @override
  Future<Ledger> load() async {
    if (_attempts++ == 0) throw const FormatException();
    return Ledger(const [], const [], BigInt.zero);
  }
}
