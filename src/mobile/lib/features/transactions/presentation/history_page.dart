import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/format/finance_format.dart';
import '../../../core/network/api_client.dart';
import '../../../design_system/app_theme.dart';
import '../../../widgets/ledger_cards.dart';
import '../data/transaction_repository.dart';
import 'ledger_list.dart';
import 'ledger_view_model.dart';

const _emptyFilter = (
  walletId: null as String?,
  category: null as FinanceCategory?,
  startDate: null as String?,
  endDate: null as String?,
  search: '',
);

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  HistoryFilter _filter = _emptyFilter;
  Ledger? _ledger;
  final _entries = <String, TransactionEntry>{};
  int _page = 0;
  int _request = 0;
  bool _hasMore = false;
  bool _loading = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final model = context.watch<LedgerViewModel>();
    if (model.ledger != null && !identical(model.ledger, _ledger)) {
      _ledger = model.ledger;
      _load(model, reset: true);
    }
  }

  Future<void> _load(LedgerViewModel model, {bool reset = false}) async {
    final request = ++_request;
    if (reset) {
      _entries.clear();
      _page = 0;
      _hasMore = false;
    }
    _error = null;
    _loading = true;
    try {
      final result = await model.history(_filter, _page + 1);
      if (!mounted || request != _request) return;
      setState(() {
        for (final entry in result.entries) {
          _entries[entry.id] = entry;
        }
        _page++;
        _hasMore = result.hasMore;
        _loading = false;
      });
    } on Exception catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error is ApiException
            ? error.message
            : 'Không tải được giao dịch.';
        _loading = false;
      });
    }
  }

  void _apply(HistoryFilter filter) {
    if (filter == _filter) return;
    final model = context.read<LedgerViewModel>();
    setState(() {
      _filter = filter;
      _load(model, reset: true);
    });
  }

  Future<void> _openFilters(Ledger ledger) async {
    final categories = context.read<LedgerViewModel>().historyCategories();
    final result = await showModalBottomSheet<HistoryFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _HistoryFilters(
        initial: _filter,
        wallets: [...ledger.wallets, ...ledger.inactiveWallets],
        categories: categories,
      ),
    );
    if (mounted && result != null) _apply(result);
  }

  @override
  Widget build(BuildContext context) => LedgerList(
    pageKey: 'history',
    content: (ledger) {
      final byDay = <String, List<Widget>>{};
      for (final entry in _entries.values) {
        (byDay[displayDate(entry.occurredAt)] ??= []).addAll([
          TransactionTile(
            entry: entry,
            walletName: entry.walletName ?? walletName(ledger, entry.walletId),
          ),
          const SizedBox(height: 8),
        ]);
      }
      final wallet = [
        ...ledger.wallets,
        ...ledger.inactiveWallets,
      ].where((wallet) => wallet.id == _filter.walletId).firstOrNull;
      return [
        TextField(
          decoration: const InputDecoration(
            labelText: 'Tìm giao dịch',
            hintText: 'Tên danh mục hoặc ghi chú',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) => _apply((
            walletId: _filter.walletId,
            category: _filter.category,
            startDate: _filter.startDate,
            endDate: _filter.endDate,
            search: value.trim(),
          )),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final label in [
              _filter.startDate == null ? 'Thời gian' : 'Khoảng ngày đã chọn',
              wallet?.name ?? 'Tất cả ví',
              _filter.category?.name ?? 'Danh mục',
            ])
              ActionChip(
                label: Text(label),
                onPressed: () => _openFilters(ledger),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (!_loading && _error == null && byDay.isEmpty)
          const Text('Chưa có giao dịch.'),
        for (final day in byDay.entries) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              day.key,
              style: const TextStyle(
                color: ink,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
          ),
          ...day.value,
        ],
        if (_loading) const LinearProgressIndicator(),
        if (_error case final error?) ...[
          Text(error),
          TextButton(onPressed: _nextPage, child: const Text('Tải lại')),
        ] else if (_hasMore && !_loading)
          TextButton(
            onPressed: _nextPage,
            child: const Text('Tải thêm giao dịch'),
          ),
      ];
    },
  );

  void _nextPage() {
    if (_loading) return;
    setState(() {
      _load(context.read<LedgerViewModel>());
    });
  }
}

class _HistoryFilters extends StatefulWidget {
  const _HistoryFilters({
    required this.initial,
    required this.wallets,
    required this.categories,
  });

  final HistoryFilter initial;
  final List<Wallet> wallets;
  final Future<List<FinanceCategory>> categories;

  @override
  State<_HistoryFilters> createState() => _HistoryFiltersState();
}

class _HistoryFiltersState extends State<_HistoryFilters> {
  late String? _wallet = widget.initial.walletId;
  late FinanceCategory? _category = widget.initial.category;
  late DateTimeRange? _range = widget.initial.startDate == null
      ? null
      : DateTimeRange(
          start: DateTime.parse(widget.initial.startDate!),
          end: DateTime.parse(widget.initial.endDate!),
        );

  String? _day(DateTime? date) => date?.toIso8601String().substring(0, 10);

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(spacing),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Lọc giao dịch', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () async {
              final range = await showDateRangePicker(
                context: context,
                firstDate: DateTime(1900),
                lastDate: DateTime(2100, 12, 31),
                initialDateRange: _range,
              );
              if (mounted && range != null) setState(() => _range = range);
            },
            child: Text(
              _range == null
                  ? 'Khoảng thời gian'
                  : '${displayDate(_range!.start)} – ${displayDate(_range!.end)}',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: widget.wallets.any((wallet) => wallet.id == _wallet)
                ? _wallet
                : '',
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Nguồn tiền'),
            items: [
              const DropdownMenuItem(value: '', child: Text('Tất cả ví')),
              for (final wallet in widget.wallets)
                DropdownMenuItem(value: wallet.id, child: Text(wallet.name)),
            ],
            onChanged: (value) =>
                setState(() => _wallet = value == '' ? null : value),
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<FinanceCategory>>(
            future: widget.categories,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('Không tải được danh mục.');
              }
              if (!snapshot.hasData) return const LinearProgressIndicator();
              final categories = snapshot.data!;
              return DropdownButtonFormField<FinanceCategory>(
                initialValue: categories.contains(_category) ? _category : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Danh mục'),
                hint: const Text('Tất cả danh mục'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Tất cả danh mục'),
                  ),
                  for (final category in categories)
                    DropdownMenuItem(
                      value: category,
                      child: Text(
                        '${category.kind == TransactionKind.income ? 'Thu nhập' : 'Chi tiêu'} · ${category.name}',
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _category = value),
              );
            },
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.pop(context, (
              walletId: _wallet,
              category: _category,
              startDate: _day(_range?.start),
              endDate: _day(_range?.end),
              search: widget.initial.search,
            )),
            child: const Text('Áp dụng bộ lọc'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, (
              walletId: null as String?,
              category: null as FinanceCategory?,
              startDate: null as String?,
              endDate: null as String?,
              search: widget.initial.search,
            )),
            child: const Text('Xóa bộ lọc'),
          ),
        ],
      ),
    ),
  );
}
