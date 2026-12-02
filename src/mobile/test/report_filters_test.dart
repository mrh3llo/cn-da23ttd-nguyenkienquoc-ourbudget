import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ourbudget/core/config/api_config.dart';
import 'package:ourbudget/core/network/api_client.dart';
import 'package:ourbudget/features/reports/presentation/reports_page.dart';
import 'package:ourbudget/features/transactions/data/transaction_repository.dart';
import 'package:ourbudget/features/transactions/presentation/ledger_view_model.dart';

class _ReportApi extends ApiClient {
  _ReportApi() : super(const ApiConfig());

  final requests = <Map<String, String>>[];
  final results = <Completer<Map<String, dynamic>>>[];

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String> query = const {},
  }) {
    expect(path, 'reports');
    requests.add(query);
    final result = Completer<Map<String, dynamic>>();
    results.add(result);
    return result.future;
  }
}

void main() {
  testWidgets('lọc báo cáo, bỏ phản hồi cũ và phân biệt lỗi với kỳ trống', (
    tester,
  ) async {
    final api = _ReportApi();
    final ledger = LedgerViewModel(FakeTransactionRepository());
    addTearDown(ledger.dispose);
    await ledger.load();
    await tester.pumpWidget(
      MaterialApp(
        home: ReportsPage(api: api, ledger: ledger),
      ),
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.tap(find.byTooltip('Tháng trước'));
    await tester.pump();
    expect(api.requests[1]['start_date'], isNot(api.requests[0]['start_date']));
    api.results.first.completeError(const FormatException());
    await tester.pump();
    expect(find.text('Không tải được báo cáo.'), findsNothing);

    api.results[1].complete({
      'has_transactions': false,
      'income': '0',
      'expense': '0',
      'categories': [],
      'weeks': [],
    });
    await tester.pump();
    expect(find.text('Kỳ này chưa có khoản thu hoặc chi.'), findsOneWidget);
    await tester.tap(find.text('Tất cả ví'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiền mặt').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(api.requests.last['wallet_id'], 'cash');
    api.results.last.completeError(const FormatException());
    await tester.pumpAndSettle();
    expect(find.text('Không tải được báo cáo.'), findsOneWidget);
    await tester.tap(find.text('Tải lại báo cáo'));
    await tester.pump();
    expect(api.requests.last['wallet_id'], 'cash');
    api.results.last.complete({
      'has_transactions': true,
      'income': '100000',
      'expense': '25000',
      'categories': [
        {'name': 'Ăn uống', 'expense': '25000'},
        {'name': 'Đi lại', 'expense': '1000'},
      ],
      'weeks': [
        {'week_start': '2026-11-23', 'income': '100000', 'expense': '25000'},
        {'week_start': '2026-11-30', 'income': '0', 'expense': '1000'},
      ],
    });
    await tester.pumpAndSettle();
    expect(find.text('Thu: 100.000 đ'), findsOneWidget);
    expect(find.text('Ăn uống'), findsOneWidget);
    expect(find.text('Tuần từ 2026-11-23'), findsOneWidget);
    expect(find.byType(Divider), findsNWidgets(2));
  });
}
