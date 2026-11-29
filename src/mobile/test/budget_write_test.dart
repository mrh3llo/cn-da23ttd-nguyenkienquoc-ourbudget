import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ourbudget/app/ourbudget_app.dart';

void main() {
  testWidgets('thêm rồi xóa ngân sách tháng hiện tại', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const OurBudgetApp(demo: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thêm ngân sách'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('budget-amount')), '500000');
    await tester.tap(find.text('Lưu ngân sách'));
    await tester.pumpAndSettle();
    expect(find.textContaining('500.000'), findsWidgets);

    await tester.tap(find.byTooltip('Xóa ngân sách'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Xóa ngân sách'), findsNothing);
  });
}
