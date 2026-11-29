import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ourbudget/features/transactions/data/transaction_repository.dart';
import 'package:ourbudget/features/transactions/presentation/ledger_view_model.dart';
import 'package:ourbudget/widgets/ledger_cards.dart';

class _BudgetReadRepository extends FakeTransactionRepository {
  final reads = <Completer<List<BudgetSummary>>>[];

  @override
  Future<List<BudgetSummary>> budgets() {
    final read = Completer<List<BudgetSummary>>();
    reads.add(read);
    return read.future;
  }
}

void main() {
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
