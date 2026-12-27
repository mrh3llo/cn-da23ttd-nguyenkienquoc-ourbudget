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
    return RefreshIndicator.noSpinner(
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
          if (model.loadingBudgets)
            const Padding(
              padding: EdgeInsets.only(bottom: spacing),
              child: LinearProgressIndicator(),
            ),
          if (model.budgetLoadFailed)
            BudgetLoadError(retry: model.refreshBudgets),
          if (!model.loadingBudgets &&
              !model.budgetLoadFailed &&
              model.budgets.isEmpty)
            const Text('Chưa có ngân sách.'),
          for (final budget in model.budgets) ...[
            BudgetProgressCard(
              budget: budget,
              onTap: budget.id == null
                  ? null
                  : () => _openBudget(context, model, budget.id!),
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

  Future<void> _openBudget(
    BuildContext context,
    LedgerViewModel model,
    String id,
  ) async {
    try {
      final budget = await model.budget(id);
      if (!context.mounted) return;
      final edit = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Chi tiết ngân sách'),
          content: BudgetProgressCard(budget: budget),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Đóng'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sửa ngân sách'),
            ),
          ],
        ),
      );
      if (edit == true && context.mounted) {
        await _addBudget(context, model, budget: budget);
      }
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _addBudget(
    BuildContext context,
    LedgerViewModel model, {
    BudgetSummary? budget,
  }) async {
    final values = await showModalBottomSheet<BudgetDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BudgetForm(
        budget: budget,
        loadCategories: () => model.watchCategories(TransactionKind.expense),
      ),
    );
    if (values == null || !context.mounted) return;
    try {
      await model.saveBudget(values, existing: budget);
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
  const _BudgetForm({required this.loadCategories, this.budget});

  final Stream<List<FinanceCategory>> Function() loadCategories;
  final BudgetSummary? budget;

  @override
  State<_BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends State<_BudgetForm> {
  late final _amount = TextEditingController(
    text: widget.budget?.limit.toString(),
  );
  late String _categoryId = widget.budget?.categoryId ?? '';
  late BudgetPeriod _period = widget.budget?.period ?? BudgetPeriod.monthly;
  late DateTime? _start = DateTime.tryParse(widget.budget?.startDate ?? '');
  late DateTime? _end = DateTime.tryParse(widget.budget?.endDate ?? '');
  String? _error;
  late var _categories = widget.loadCategories();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<FinanceCategory>>(
      stream: _categories,
      builder: (context, snapshot) {
        final categories = snapshot.data ?? const <FinanceCategory>[];
        final previous = widget.budget?.categoryId;
        final showPrevious =
            previous != null &&
            !categories.any((category) => category.id == previous);
        final categoryAvailable =
            _categoryId.isEmpty ||
            _categoryId == previous ||
            categories.any((category) => category.id == _categoryId);
        return SingleChildScrollView(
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
                widget.budget == null ? 'Thêm ngân sách' : 'Sửa ngân sách',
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
              if (!snapshot.hasData && !snapshot.hasError)
                const LinearProgressIndicator(),
              if (snapshot.hasError)
                TextButton(
                  onPressed: () =>
                      setState(() => _categories = widget.loadCategories()),
                  child: const Text('Không tải được danh mục. Tải lại'),
                ),
              DropdownButtonFormField<String>(
                key: ValueKey(categoryAvailable),
                initialValue: categoryAvailable ? _categoryId : null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Chọn danh mục chi tiêu',
                ),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Tất cả chi tiêu'),
                  ),
                  for (final category in categories)
                    DropdownMenuItem(
                      value: category.id,
                      child: Text(category.name),
                    ),
                  if (showPrevious)
                    DropdownMenuItem(
                      value: previous,
                      child: Text(widget.budget!.name),
                    ),
                ],
                onChanged: (value) => setState(() => _categoryId = value ?? ''),
              ),
              if (!categoryAvailable)
                const Text(
                  'Danh mục không còn khả dụng. Hãy chọn lại.',
                  style: TextStyle(color: expense),
                ),
              const SizedBox(height: 12),
              DropdownButtonFormField<BudgetPeriod>(
                initialValue: _period,
                decoration: const InputDecoration(labelText: 'Kỳ ngân sách'),
                items: [
                  for (final period in BudgetPeriod.values)
                    DropdownMenuItem(value: period, child: Text(period.label)),
                ],
                onChanged: (value) => setState(() {
                  _period = value!;
                  _error = null;
                }),
              ),
              if (_period == BudgetPeriod.custom) ...[
                _dateField('Ngày bắt đầu', _start, (date) => _start = date),
                _dateField('Ngày kết thúc', _end, (date) => _end = date),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: expense)),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: categoryAvailable ? _submit : null,
                child: const Text('Lưu ngân sách'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _dateField(
    String label,
    DateTime? value,
    ValueChanged<DateTime> assign,
  ) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(
      value == null
          ? 'Chưa chọn'
          : '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}',
    ),
    trailing: const Icon(Icons.calendar_today_outlined),
    onTap: () async {
      final now = vietnamTime(DateTime.now());
      final date = await showDatePicker(
        context: context,
        initialDate: value ?? DateTime(now.year, now.month, now.day),
        firstDate: DateTime(1),
        lastDate: DateTime(9999, 12, 31),
        helpText: label,
      );
      if (date != null && mounted) {
        setState(() {
          assign(date);
          _error = null;
        });
      }
    },
  );

  void _submit() {
    String? date(DateTime? value) => value?.toIso8601String().split('T').first;
    final text = _amount.text.replaceAll('.', '');
    final limit = text.isEmpty ? null : BigInt.tryParse(text);
    if (limit == null || limit <= BigInt.zero) {
      setState(() => _error = 'Hạn mức phải lớn hơn 0.');
      return;
    }
    if (_period == BudgetPeriod.custom) {
      if (_start == null || _end == null) {
        setState(() => _error = 'Chọn ngày bắt đầu và ngày kết thúc.');
        return;
      }
      if (_end!.isBefore(_start!)) {
        setState(() => _error = 'Ngày kết thúc không được trước ngày bắt đầu.');
        return;
      }
    }
    Navigator.pop(context, (
      limit: limit,
      categoryId: _categoryId.isEmpty ? null : _categoryId,
      period: _period,
      startDate: _period == BudgetPeriod.custom ? date(_start) : null,
      endDate: _period == BudgetPeriod.custom ? date(_end) : null,
    ));
  }
}
