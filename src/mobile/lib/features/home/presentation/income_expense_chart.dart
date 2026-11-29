import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/format/finance_format.dart';
import '../../../design_system/app_theme.dart';
import '../../transactions/data/transaction_repository.dart';

enum ChartGrouping { day, month, year }

class ChartBucket {
  const ChartBucket(this.label, this.income, this.expense);

  final String label;
  final BigInt income;
  final BigInt expense;
}

// One bucket list per app screen; keeps the bar chart a pure function of the ledger.
List<ChartBucket> incomeExpenseBuckets(
  Ledger ledger,
  ChartGrouping grouping,
  DateTime now,
) {
  final today = vietnamTime(now);
  final count = switch (grouping) {
    ChartGrouping.day => 7,
    ChartGrouping.month => 6,
    ChartGrouping.year => 5,
  };
  final keys = <int>[];
  final labels = <String>[];
  for (var offset = count - 1; offset >= 0; offset--) {
    switch (grouping) {
      case ChartGrouping.day:
        final day = DateTime(today.year, today.month, today.day - offset);
        keys.add(day.year * 10000 + day.month * 100 + day.day);
        labels.add('${_two(day.day)}/${_two(day.month)}');
      case ChartGrouping.month:
        final month = DateTime(today.year, today.month - offset);
        keys.add(month.year * 100 + month.month);
        labels.add('T${month.month}/${month.year}');
      case ChartGrouping.year:
        final year = today.year - offset;
        keys.add(year);
        labels.add('$year');
    }
  }
  final income = List.filled(count, BigInt.zero);
  final expense = List.filled(count, BigInt.zero);
  for (final entry in ledger.entries) {
    // Wallet transfers move money internally; the rules exclude them from income/expense.
    if (entry.destinationWalletId != null) continue;
    final at = entry.occurredAt;
    final key = switch (grouping) {
      ChartGrouping.day => at.year * 10000 + at.month * 100 + at.day,
      ChartGrouping.month => at.year * 100 + at.month,
      ChartGrouping.year => at.year,
    };
    final index = keys.indexOf(key);
    if (index < 0) continue;
    if (entry.amount.isNegative) {
      expense[index] += entry.amount.abs();
    } else {
      income[index] += entry.amount;
    }
  }
  return [
    for (var i = 0; i < count; i++) ChartBucket(labels[i], income[i], expense[i]),
  ];
}

String _two(int value) => value.toString().padLeft(2, '0');

class IncomeExpenseChart extends StatefulWidget {
  const IncomeExpenseChart({super.key, required this.ledger});

  final Ledger ledger;

  @override
  State<IncomeExpenseChart> createState() => _IncomeExpenseChartState();
}

class _IncomeExpenseChartState extends State<IncomeExpenseChart> {
  ChartGrouping _grouping = ChartGrouping.month;

  @override
  Widget build(BuildContext context) {
    final buckets = incomeExpenseBuckets(
      widget.ledger,
      _grouping,
      DateTime.now(),
    );
    final totalIncome = buckets.fold(
      BigInt.zero,
      (sum, bucket) => sum + bucket.income,
    );
    final totalExpense = buckets.fold(
      BigInt.zero,
      (sum, bucket) => sum + bucket.expense,
    );
    final max = buckets.fold(
      BigInt.zero,
      (max, bucket) => [max, bucket.income, bucket.expense].reduce(
        (a, b) => a > b ? a : b,
      ),
    );
    final empty = totalIncome == BigInt.zero && totalExpense == BigInt.zero;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(spacing),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'So sánh thu chi',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                Semantics(
                  label: 'Nhóm theo thời gian',
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: outline),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<ChartGrouping>(
                          value: _grouping,
                          isDense: true,
                          borderRadius: BorderRadius.circular(8),
                          icon: const Icon(
                            Icons.arrow_drop_down,
                            color: muted,
                            size: 20,
                          ),
                          style: const TextStyle(fontSize: 13, color: muted),
                          items: const [
                            DropdownMenuItem(
                              value: ChartGrouping.day,
                              child: Text('Ngày'),
                            ),
                            DropdownMenuItem(
                              value: ChartGrouping.month,
                              child: Text('Tháng'),
                            ),
                            DropdownMenuItem(
                              value: ChartGrouping.year,
                              child: Text('Năm'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _grouping = value);
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _Legend(color: income, label: 'Thu', value: totalIncome),
                _Legend(color: expense, label: 'Chi', value: totalExpense),
              ],
            ),
            const SizedBox(height: 12),
            if (empty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Chưa có dữ liệu thu chi trong khoảng thời gian này.',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                ),
              )
            else ...[
              SizedBox(
                height: 120,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final bucket in buckets)
                      Expanded(
                        child: Tooltip(
                          message:
                              '${bucket.label}\n'
                              'Thu: ${formatVnd(bucket.income)}\n'
                              'Chi: ${formatVnd(bucket.expense)}',
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: _Bar(
                                  value: bucket.income,
                                  max: max,
                                  color: income,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Expanded(
                                child: _Bar(
                                  value: bucket.expense,
                                  max: max,
                                  color: expense,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Container(height: 1, color: outline),
              const SizedBox(height: 4),
              Row(
                children: [
                  for (final bucket in buckets)
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          bucket.label,
                          maxLines: 1,
                          style: const TextStyle(color: muted, fontSize: 10),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, required this.value});

  final Color color;
  final String label;
  final BigInt value;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(
        '$label ${formatVnd(value)}',
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          fontFeatures: numeric,
        ),
      ),
    ],
  );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.max, required this.color});

  final BigInt value;
  final BigInt max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final factor = value == BigInt.zero || max == BigInt.zero
        ? 0.0
        : math.max(0.02, value.toDouble() / max.toDouble());
    return FractionallySizedBox(
      heightFactor: factor,
      alignment: Alignment.bottomCenter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
