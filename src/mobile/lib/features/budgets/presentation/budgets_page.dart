import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/format/finance_format.dart';
import '../../../core/network/api_client.dart';
import '../../../design_system/app_theme.dart';
import '../../../widgets/ledger_cards.dart';
import '../../reports/presentation/reports_page.dart';
import '../../transactions/data/transaction_repository.dart';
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
          FilledButton.icon(
            onPressed: () => _addBudget(context, model),
            icon: const Icon(Icons.add),
            label: const Text('Thêm ngân sách'),
          ),
          const SizedBox(height: 8),
          if (model.loadingBudgets) const LinearProgressIndicator(),
          if (model.budgetLoadFailed)
            BudgetLoadError(retry: model.refreshBudgets),
          if (!model.loadingBudgets &&
              !model.budgetLoadFailed &&
              model.budgets.isEmpty)
            const Text('Chưa có ngân sách.'),
          for (final budget in model.budgets) ...[
            BudgetProgressCard(
              budget: budget,
              onDelete: budget.id == null
                  ? null
                  : () => _deleteBudget(context, model, budget),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Future<void> _addBudget(BuildContext context, LedgerViewModel model) async {
    final values =
        await showModalBottomSheet<
          ({BigInt limit, String? categoryId, String startDate, String endDate})
        >(
          context: context,
          isScrollControlled: true,
          builder: (_) => _BudgetForm(
            categories: model.categories(TransactionKind.expense),
          ),
        );
    if (values == null || !context.mounted) return;
    try {
      await model.createBudget(
        limit: values.limit,
        period: 'MONTH',
        startDate: values.startDate,
        endDate: values.endDate,
        categoryId: values.categoryId,
      );
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _deleteBudget(
    BuildContext context,
    LedgerViewModel model,
    BudgetSummary budget,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa ngân sách?'),
        content: Text('Ngân sách "${budget.name}" sẽ bị xóa.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await model.deleteBudget(budget.id!);
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }
}

class _BudgetForm extends StatefulWidget {
  const _BudgetForm({required this.categories});

  final Future<List<FinanceCategory>> categories;

  @override
  State<_BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends State<_BudgetForm> {
  final _amount = TextEditingController();
  String _categoryId = '';
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final today = vietnamTime(DateTime.now());
    final start = DateTime(today.year, today.month, 1);
    final end = DateTime(today.year, today.month + 1, 0);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        spacing,
        spacing,
        spacing,
        MediaQuery.viewInsetsOf(context).bottom + spacing,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Thêm ngân sách tháng ${today.month}/${today.year}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('budget-amount'),
            controller: _amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontFeatures: numeric),
            decoration: const InputDecoration(
              labelText: 'Hạn mức',
              suffixText: 'đ',
            ),
            inputFormatters: [
              TextInputFormatter.withFunction(
                (old, next) =>
                    RegExp(r'^[0-9.]*$').hasMatch(next.text) ? next : old,
              ),
            ],
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<FinanceCategory>>(
            future: widget.categories,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              return DropdownButtonFormField<String>(
                initialValue: _categoryId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Danh mục'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Tất cả chi tiêu'),
                  ),
                  for (final category
                      in snapshot.data ?? const <FinanceCategory>[])
                    DropdownMenuItem(
                      value: category.id,
                      child: Text(category.name),
                    ),
                ],
                onChanged: (value) => setState(() => _categoryId = value ?? ''),
              );
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: expense)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => _submit(start, end),
            child: const Text('Lưu ngân sách'),
          ),
        ],
      ),
    );
  }

  void _submit(DateTime start, DateTime end) {
    String date(DateTime value) =>
        '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
    final text = _amount.text.replaceAll('.', '');
    final limit = text.isEmpty ? null : BigInt.tryParse(text);
    if (limit == null || limit <= BigInt.zero) {
      setState(() => _error = 'Hạn mức phải lớn hơn 0.');
      return;
    }
    Navigator.pop(context, (
      limit: limit,
      categoryId: _categoryId.isEmpty ? null : _categoryId,
      startDate: date(start),
      endDate: date(end),
    ));
  }
}
