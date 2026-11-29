import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ourbudget/core/format/finance_format.dart';
import 'package:ourbudget/design_system/app_theme.dart';
import 'package:ourbudget/features/home/presentation/income_expense_chart.dart';
import 'package:ourbudget/features/transactions/data/transaction_repository.dart';

void main() {
  // 12:00 in Asia/Ho_Chi_Minh regardless of the host timezone.
  final now = DateTime.utc(2026, 11, 22, 5);

  TransactionEntry entry(String id, DateTime at, int amount, {String? to}) =>
      TransactionEntry(
        id: id,
        category: 'Kiểm thử',
        walletId: 'w1',
        destinationWalletId: to,
        amount: BigInt.from(amount),
        occurredAt: at,
      );

  test('day buckets exclude transfers and keep expenses positive', () {
    final ledger = Ledger(const [], [
      entry('1', DateTime.utc(2026, 11, 22, 5), 100000),
      entry('2', DateTime.utc(2026, 11, 22, 5), -40000),
      entry('3', DateTime.utc(2026, 11, 22, 5), 500000, to: 'w2'),
      entry('4', DateTime.utc(2026, 11, 21, 5), -10000),
      entry('5', DateTime.utc(2026, 11, 15, 5), 999),
    ], BigInt.zero);

    final buckets = incomeExpenseBuckets(ledger, ChartGrouping.day, now);

    expect(buckets, hasLength(7));
    expect(buckets.last.label, '22/11');
    expect(buckets.last.income, BigInt.from(100000));
    expect(buckets.last.expense, BigInt.from(40000));
    expect(buckets[5].expense, BigInt.from(10000));
    expect(
      buckets.fold(BigInt.zero, (sum, bucket) => sum + bucket.income),
      BigInt.from(100000),
    );
    expect(
      buckets.fold(BigInt.zero, (sum, bucket) => sum + bucket.expense),
      BigInt.from(50000),
    );
  });

  test('month and year buckets cross year boundaries', () {
    final ledger = Ledger(const [], [
      entry('1', DateTime.utc(2026, 11, 1, 5), 1000),
      entry('2', DateTime.utc(2026, 8, 1, 5), -2000),
      entry('3', DateTime.utc(2025, 12, 31, 5), 3000),
    ], BigInt.zero);

    final months = incomeExpenseBuckets(ledger, ChartGrouping.month, now);
    expect(months.map((bucket) => bucket.label), [
      'T6/2026',
      'T7/2026',
      'T8/2026',
      'T9/2026',
      'T10/2026',
      'T11/2026',
    ]);
    expect(months[2].expense, BigInt.from(2000));
    expect(months.last.income, BigInt.from(1000));

    final years = incomeExpenseBuckets(ledger, ChartGrouping.year, now);
    expect(years.map((bucket) => bucket.label), [
      '2022',
      '2023',
      '2024',
      '2025',
      '2026',
    ]);
    expect(years[3].income, BigInt.from(3000));
    expect(years.last.income, BigInt.from(1000));
  });

  testWidgets('renders on a narrow screen and switches grouping', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final today = vietnamTime(DateTime.now());
    final ledger = Ledger(const [], [
      entry('1', today, 100000),
      entry('2', today, -4000),
    ], BigInt.zero);

    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: Scaffold(body: IncomeExpenseChart(ledger: ledger)),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('T${today.month}/${today.year}'), findsOneWidget);
    expect(find.text('Thu 100.000 đ'), findsOneWidget);
    expect(find.text('Chi 4.000 đ'), findsOneWidget);

    final bars = find.byWidgetPredicate(
      (widget) =>
          widget is FractionallySizedBox &&
          (widget.heightFactor ?? 0) > 0 &&
          widget.child is DecoratedBox,
    );
    expect(bars, findsNWidgets(2));
    expect(
      tester.getSize(bars.first).height,
      greaterThan(tester.getSize(bars.last).height),
    );
    expect(
      tester.getBottomLeft(bars.first).dy,
      closeTo(tester.getBottomLeft(bars.last).dy, 0.01),
    );

    await tester.tap(find.byType(DropdownButton<ChartGrouping>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ngày').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final day = today.day.toString().padLeft(2, '0');
    final month = today.month.toString().padLeft(2, '0');
    expect(find.text('$day/$month'), findsOneWidget);
  });
}
