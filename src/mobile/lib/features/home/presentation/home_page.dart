import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../widgets/ledger_cards.dart';
import '../../transactions/presentation/ledger_list.dart';
import '../../transactions/presentation/ledger_view_model.dart';
import 'income_expense_chart.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.openHistory,
    required this.openBudget,
  });

  final VoidCallback openHistory;
  final VoidCallback openBudget;

  @override
  Widget build(BuildContext context) => LedgerList(
    pageKey: 'home',
    content: (ledger) {
      final model = context.watch<LedgerViewModel>();
      final budget = model.homeBudget;
      return [
        BalanceHeaderCard(total: ledger.totalBalance),
        const SizedBox(height: 12),
        if (model.budgetLoadFailed)
          BudgetLoadError(retry: model.refreshBudgets),
        if (budget != null)
          BudgetProgressCard(
            budget: budget,
            onTap: openBudget,
            showPeriod: false,
          ),
        const SizedBox(height: 12),
        IncomeExpenseChart(ledger: ledger),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Giao dịch gần đây',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(onPressed: openHistory, child: const Text('Xem tất cả')),
          ],
        ),
        if (ledger.entries.isEmpty) const Text('Chưa có giao dịch.'),
        for (final entry in ledger.entries.take(3)) ...[
          TransactionTile(
            entry: entry,
            walletName: walletName(ledger, entry.walletId),
          ),
          const SizedBox(height: 8),
        ],
      ];
    },
  );
}
