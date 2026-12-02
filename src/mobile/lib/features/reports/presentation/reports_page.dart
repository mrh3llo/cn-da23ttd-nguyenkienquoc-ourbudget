import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/format/finance_format.dart';
import '../../../core/network/api_client.dart';
import '../../../design_system/app_theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../transactions/presentation/ledger_view_model.dart';

typedef _Report = ({
  bool hasTransactions,
  String income,
  String expense,
  List<({String name, String expense})> categories,
  List<({String start, String income, String expense})> weeks,
});

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, required this.api, required this.ledger});

  final ApiClient api;
  final LedgerViewModel ledger;

  static void open(BuildContext context) {
    final api = context.read<AuthController>().api;
    final ledger = context.read<LedgerViewModel>();
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ReportsPage(api: api, ledger: ledger),
      ),
    );
  }

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late final _today = vietnamTime(DateTime.now());
  late var _month = DateTime.utc(_today.year, _today.month);
  String? _walletId;
  late var _report = _load();

  String _date(DateTime date) => date.toIso8601String().substring(0, 10);

  Future<_Report> _load() async {
    final report = await widget.api.get(
      'reports',
      query: {
        'start_date': _date(_month),
        'end_date': _date(DateTime.utc(_month.year, _month.month + 1, 0)),
        'wallet_id': ?_walletId,
      },
    );
    return (
      hasTransactions: report['has_transactions'] as bool,
      income: _amount(report, 'income'),
      expense: _amount(report, 'expense'),
      categories: [
        for (final row
            in (report['categories'] as List).cast<Map<String, dynamic>>())
          (name: row['name'] as String, expense: _amount(row, 'expense')),
      ],
      weeks: [
        for (final row
            in (report['weeks'] as List).cast<Map<String, dynamic>>())
          (
            start: row['week_start'] as String,
            income: _amount(row, 'income'),
            expense: _amount(row, 'expense'),
          ),
      ],
    );
  }

  void _changeMonth(int offset) => setState(() {
    _month = DateTime.utc(_month.year, _month.month + offset);
    _report = _load();
  });

  String _amount(Map<String, dynamic> row, String field) =>
      formatVnd(decodeVnd(row[field]));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Báo cáo thống kê')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(spacing),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'Tháng trước',
                onPressed: () => _changeMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Text('Tháng ${_month.month}/${_month.year}'),
              IconButton(
                tooltip: 'Tháng sau',
                onPressed: () => _changeMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          ListenableBuilder(
            listenable: widget.ledger,
            builder: (context, _) {
              final ledger = widget.ledger.ledger;
              final wallets = [
                ...?ledger?.wallets,
                ...?ledger?.inactiveWallets,
              ];
              return DropdownButtonFormField<String>(
                initialValue: _walletId ?? '',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Nguồn tiền'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Tất cả ví')),
                  for (final wallet in wallets)
                    DropdownMenuItem(
                      value: wallet.id,
                      child: Text(wallet.name),
                    ),
                ],
                onChanged: (id) => setState(() {
                  _walletId = id == '' ? null : id;
                  _report = _load();
                }),
              );
            },
          ),
          const SizedBox(height: 12),
          FutureBuilder<_Report>(
            future: _report,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Không tải được báo cáo.'),
                    TextButton(
                      onPressed: () => setState(() {
                        _report = _load();
                      }),
                      child: const Text('Tải lại báo cáo'),
                    ),
                  ],
                );
              }
              final report = snapshot.requireData;
              if (!report.hasTransactions) {
                return const Text('Kỳ này chưa có khoản thu hoặc chi.');
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: ListTile(
                      title: Text('Thu: ${report.income}'),
                      subtitle: Text('Chi: ${report.expense}'),
                    ),
                  ),
                  if (report.categories.isNotEmpty) ...[
                    const ListTile(title: Text('Chi theo danh mục')),
                    for (final (index, row) in report.categories.indexed) ...[
                      ListTile(
                        title: Text(row.name),
                        trailing: Text(row.expense),
                      ),
                      if (index < report.categories.length - 1)
                        const Divider(
                          height: 1,
                          indent: spacing,
                          endIndent: spacing,
                          color: outline,
                        ),
                    ],
                  ],
                  const ListTile(title: Text('Thu chi theo tuần')),
                  for (final (index, row) in report.weeks.indexed) ...[
                    ListTile(
                      title: Text('Tuần từ ${row.start}'),
                      subtitle: Text('Thu ${row.income} · Chi ${row.expense}'),
                    ),
                    if (index < report.weeks.length - 1)
                      const Divider(
                        height: 1,
                        indent: spacing,
                        endIndent: spacing,
                        color: outline,
                      ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}
