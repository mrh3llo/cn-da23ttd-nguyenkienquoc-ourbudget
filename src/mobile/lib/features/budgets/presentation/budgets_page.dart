import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../design_system/app_theme.dart';
import '../../../widgets/ledger_cards.dart';
import '../../reports/presentation/reports_page.dart';
import '../../transactions/presentation/ledger_view_model.dart';

class BudgetsPage extends StatelessWidget {
  const BudgetsPage({super.key, this.showReports = false});

  final bool showReports;

  @override
  Widget build(BuildContext context) {
    final model = context.watch<LedgerViewModel>();
    return RefreshIndicator(
      onRefresh: model.refreshBudgets,
      child: ListView(
        key: const PageStorageKey('budgets'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(spacing, 8, spacing, 72),
        children: [
          if (showReports)
            ListTile(
              leading: const Icon(Icons.bar_chart),
              title: const Text('Báo cáo thống kê'),
              onTap: () => ReportsPage.open(context),
            ),
          if (model.loadingBudgets) const LinearProgressIndicator(),
          if (model.budgetLoadFailed)
            BudgetLoadError(retry: model.refreshBudgets),
          if (!model.loadingBudgets &&
              !model.budgetLoadFailed &&
              model.budgets.isEmpty)
            const Text('Chưa có ngân sách.'),
          for (final budget in model.budgets) ...[
            BudgetProgressCard(budget: budget),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
