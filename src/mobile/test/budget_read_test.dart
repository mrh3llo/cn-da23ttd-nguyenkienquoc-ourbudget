import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ourbudget/design_system/app_theme.dart';
import 'package:ourbudget/features/budgets/presentation/budgets_page.dart';
import 'package:ourbudget/features/home/presentation/home_page.dart';
import 'package:ourbudget/features/transactions/data/transaction_repository.dart';
import 'package:ourbudget/features/transactions/presentation/history_page.dart';
import 'package:ourbudget/features/transactions/presentation/ledger_view_model.dart';
import 'package:ourbudget/widgets/ledger_cards.dart';
import 'package:provider/provider.dart';

class _BudgetReadRepository extends FakeTransactionRepository {
  final reads = <Completer<List<BudgetSummary>>>[];
  Completer<Ledger>? ledgerRefresh;

  @override
  Future<Ledger> load() => ledgerRefresh?.future ?? super.load();

  @override
  Future<List<BudgetSummary>> budgets() {
    final read = Completer<List<BudgetSummary>>();
    reads.add(read);
    return read.future;
  }
}

void main() {
  testWidgets('làm mới chừa khoảng cách chỉ khi chỉ báo đang hiện', (
    tester,
  ) async {
    final repository = _BudgetReadRepository();
    final model = LedgerViewModel(repository);
    addTearDown(model.dispose);
    await model.load();
    final budgets = [BudgetSummary('Kỳ hiện tại', BigInt.zero, BigInt.one)];
    repository.reads.last.complete(budgets);
    await Future<void>.value();
    final ledger = model.ledger!;

    for (final (page, target, budget) in [
      (
        HomePage(openHistory: () {}, openBudget: () {}),
        find.byType(BalanceHeaderCard),
        false,
      ),
      (
        const HistoryPage(),
        find.widgetWithText(TextField, 'Tìm giao dịch'),
        false,
      ),
      (const BudgetsPage(), find.byType(BudgetProgressCard), true),
    ]) {
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: model,
          child: MaterialApp(
            theme: appTheme,
            home: Scaffold(body: page),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final normalTop = tester.getTopLeft(target).dy;
      if (!budget) repository.ledgerRefresh = Completer<Ledger>();
      await tester.drag(find.byType(RefreshIndicator), const Offset(0, 320));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      final indicator = find.byWidgetPredicate(
        (widget) => widget is LinearProgressIndicator && widget.value == null,
      );
      expect(indicator, findsOneWidget);
      expect(
        tester.getTopLeft(target).dy - tester.getBottomLeft(indicator).dy,
        greaterThanOrEqualTo(spacing),
      );
      if (!budget) {
        repository.ledgerRefresh!.complete(ledger);
        repository.ledgerRefresh = null;
      }
      repository.reads.last.complete(budgets);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(target).dy, normalTop);
    }
  });

  testWidgets('hiển thị bốn mốc và giữ tỷ lệ vượt 100%', (tester) async {
    for (final (spent, percent, label, progress) in [
      (79000, '79%', 'An toàn', 0.79),
      (80000, '80%', 'Cảnh báo', 0.8),
      (100000, '100%', 'Chạm hạn mức', 1.0),
      (101000, '101%', 'Vượt hạn mức', 1.0),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BudgetProgressCard(
              budget: BudgetSummary(
                'Tổng chi tiêu',
                BigInt.from(spent),
                BigInt.from(100000),
              ),
            ),
          ),
        ),
      );
      expect(find.text(percent), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        progress,
      );
    }
  });

  test('ghi chi thành công dù tải ngân sách lỗi và có thể tải lại', () async {
    final repository = _BudgetReadRepository();
    final model = LedgerViewModel(repository);
    addTearDown(model.dispose);
    await model.load();
    final old = repository.reads.single;
    final saved = await model.save(
      category: 'Ăn uống',
      walletId: 'cash',
      amount: BigInt.from(-10000),
      occurredAt: DateTime.now(),
      note: '',
    );
    expect(saved, isTrue);
    expect(model.loadingBudgets, isTrue);
    repository.reads.last.completeError(const FormatException());
    await Future<void>.value();
    expect(model.budgetLoadFailed, isTrue);
    expect(model.saveFailure, isNull);

    final retry = model.refreshBudgets();
    final current = BudgetSummary(
      'Kỳ hiện tại',
      BigInt.from(10000),
      BigInt.from(100000),
    );
    repository.reads.last.complete([
      BudgetSummary('Kỳ cũ', BigInt.zero, BigInt.one, isCurrent: false),
      current,
    ]);
    await retry;
    old.complete([]);
    await Future<void>.value();
    expect(model.homeBudget, same(current));
    expect(model.budgetLoadFailed, isFalse);
  });
}
