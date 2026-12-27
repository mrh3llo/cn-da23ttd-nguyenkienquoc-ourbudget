import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ourbudget/app/ourbudget_app.dart';
import 'package:ourbudget/features/transactions/data/transaction_repository.dart';

void main() {
  testWidgets('thêm, đổi kỳ và xóa ngân sách', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _BudgetRepository();
    await tester.pumpWidget(
      OurBudgetApp(demo: true, createRepository: () => repository),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thêm ngân sách'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(
        DropdownButtonFormField<String>,
        'Chọn danh mục chi tiêu',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tất cả chi tiêu'), findsWidgets);
    expect(find.text('Lương'), findsNothing);
    await tester.tap(find.text('Ăn uống').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('budget-amount')), '500000');
    await tester.tap(find.text('Lưu ngân sách'));
    await tester.pumpAndSettle();
    expect(find.textContaining('500.000'), findsWidgets);
    expect(repository.selectedId, 'Ăn uống');
    await tester.tap(find.text('Ăn uống').last);
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết ngân sách'), findsOneWidget);
    await tester.tap(find.text('Sửa ngân sách'));
    await tester.pumpAndSettle();
    final period = find.byType(DropdownButtonFormField<BudgetPeriod>);
    await tester.tap(period);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tùy chọn').last);
    await tester.pumpAndSettle();
    expect(find.text('Ngày bắt đầu'), findsOneWidget);
    expect(find.text('Ngày kết thúc'), findsOneWidget);
    await tester.ensureVisible(find.text('Lưu ngân sách'));
    await tester.tap(find.text('Lưu ngân sách'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn ngày bắt đầu và ngày kết thúc.'), findsOneWidget);
    await tester.ensureVisible(period);
    await tester.tap(period);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Theo tuần').last);
    await tester.pumpAndSettle();
    expect(find.text('Ngày bắt đầu'), findsNothing);
    expect(find.text('Chọn ngày bắt đầu và ngày kết thúc.'), findsNothing);
    await tester.ensureVisible(find.text('Lưu ngân sách'));
    await tester.tap(find.text('Lưu ngân sách'));
    await tester.pumpAndSettle();
    expect(repository.savedPeriod, BudgetPeriod.weekly);

    await tester.tap(find.byTooltip('Xóa ngân sách'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Xóa ngân sách'), findsNothing);
  });
}

class _BudgetRepository extends FakeTransactionRepository {
  String? selectedId;
  BudgetPeriod? savedPeriod;

  @override
  Future<void> saveBudget(BudgetDraft draft, {BudgetSummary? existing}) {
    selectedId = draft.categoryId;
    savedPeriod = draft.period;
    return super.saveBudget(draft, existing: existing);
  }
}
