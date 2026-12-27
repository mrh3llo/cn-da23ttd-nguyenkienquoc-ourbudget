import 'dart:async';
import 'dart:math';

import '../../../core/format/finance_format.dart';
import '../../../core/network/api_client.dart';
import '../../categories/data/category_cache.dart';

enum TransactionKind { expense, income, transfer }

typedef FinanceCategory = ({String id, String name, TransactionKind kind});
typedef HistoryFilter = ({
  String? walletId,
  FinanceCategory? category,
  String? startDate,
  String? endDate,
  String search,
});
typedef HistoryPageData = ({List<TransactionEntry> entries, bool hasMore});

String newTransactionKey() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

const expenseCategories = ['Ăn uống', 'Di chuyển', 'Mua sắm', 'Hóa đơn'];
const incomeCategories = ['Lương', 'Thưởng', 'Hoàn tiền', 'Khác'];

class Wallet {
  const Wallet(this.id, this.name, this.balance, {this.isDefault = false});

  final String id;
  final String name;
  final BigInt balance;
  final bool isDefault;
}

class BudgetSummary {
  const BudgetSummary(
    this.name,
    this.spent,
    this.limit, {
    this.id,
    this.categoryId,
    this.period = BudgetPeriod.monthly,
    this.startDate,
    this.endDate,
    this.isCurrent = true,
  });

  factory BudgetSummary.fromJson(Map<String, dynamic> row) => BudgetSummary(
    row['name'] as String,
    decodeVnd(row['spent']),
    decodeVnd(row['amount_limit']),
    id: row['id'] as String?,
    categoryId: row['category_id'] as String?,
    period:
        BudgetPeriod.values.asNameMap()[row['period_type']] ??
        switch (row['period']) {
          'WEEK' => BudgetPeriod.weekly,
          'YEAR' => BudgetPeriod.custom,
          _ => BudgetPeriod.monthly,
        },
    startDate: row['start_date'] as String,
    endDate: row['end_date'] as String,
    isCurrent: row['is_current'] == true,
  );

  final String name;
  final BigInt spent;
  final BigInt limit;
  final String? id;
  final String? categoryId;
  final BudgetPeriod period;
  final String? startDate;
  final String? endDate;
  final bool isCurrent;
}

enum BudgetPeriod {
  daily('Theo ngày'),
  weekly('Theo tuần'),
  monthly('Theo tháng'),
  custom('Tùy chọn');

  const BudgetPeriod(this.label);
  final String label;
}

typedef BudgetDraft = ({
  BigInt limit,
  String? categoryId,
  BudgetPeriod period,
  String? startDate,
  String? endDate,
});

class TransactionEntry {
  TransactionEntry({
    required this.id,
    required this.category,
    required this.walletId,
    required this.amount,
    required DateTime occurredAt,
    this.destinationWalletId,
    this.destinationWalletName,
    this.walletName,
    this.note = '',
  }) : occurredAt = vietnamTime(occurredAt);

  factory TransactionEntry.fromJson(Map<String, Object?> json) {
    return TransactionEntry(
      id: json['id'] as String,
      category: json['category'] as String,
      walletId: json['wallet_id'] as String,
      destinationWalletId: json['destination_wallet_id'] as String?,
      destinationWalletName: json['destination_wallet_name'] as String?,
      walletName: json['wallet_name'] as String?,
      amount: decodeVnd(json['amount']),
      occurredAt: decodeVietnamTime(json['occurred_at']),
      note: json['note'] as String? ?? '',
    );
  }

  final String id;
  final String category;
  final String walletId;
  final String? destinationWalletId;
  final String? destinationWalletName;
  final String? walletName;
  TransactionKind get kind => destinationWalletId != null
      ? TransactionKind.transfer
      : amount.isNegative
      ? TransactionKind.expense
      : TransactionKind.income;
  final BigInt amount;
  final DateTime occurredAt;
  final String note;
}

class Ledger {
  const Ledger(
    this.wallets,
    this.entries,
    this.budgetLimit, {
    this.inactiveWallets = const [],
  });

  final List<Wallet> wallets;
  final List<TransactionEntry> entries;
  final BigInt budgetLimit;
  final List<Wallet> inactiveWallets;

  BigInt get totalBalance =>
      wallets.fold(BigInt.zero, (sum, wallet) => sum + wallet.balance);

  BudgetSummary? budgetFor(DateTime period) {
    if (budgetLimit <= BigInt.zero) return null;
    final month = vietnamTime(period);
    final spent = entries
        .where(
          (entry) =>
              entry.kind == TransactionKind.expense &&
              entry.occurredAt.year == month.year &&
              entry.occurredAt.month == month.month,
        )
        .fold(BigInt.zero, (sum, entry) => sum - entry.amount);
    return BudgetSummary('Ngân sách tháng', spent, budgetLimit);
  }
}

abstract interface class TransactionRepository {
  Future<Ledger> load();
  Future<List<BudgetSummary>> budgets();
  Future<BudgetSummary> budget(String id);
  Future<void> saveBudget(BudgetDraft draft, {BudgetSummary? existing});
  Future<void> deleteBudget(String id);
  Future<HistoryPageData> history(HistoryFilter filter, int page);
  Future<List<FinanceCategory>> historyCategories();
  Future<List<FinanceCategory>> categories(TransactionKind kind);
  Stream<List<FinanceCategory>> watchCategories(TransactionKind kind);
  Future<Ledger> create({
    String? destinationWalletId,
    String? categoryId,
    String? idempotencyKey,
    required String category,
    required String walletId,
    required BigInt amount,
    required DateTime occurredAt,
    required String note,
  });
}

class HttpTransactionRepository implements TransactionRepository {
  HttpTransactionRepository(this._api, {this._categoryCache});
  final ApiClient _api;
  final CategoryCache? _categoryCache;
  Ledger? _lastLedger;

  @override
  Future<List<BudgetSummary>> budgets() async =>
      (await _api.list('budgets')).map(BudgetSummary.fromJson).toList();

  @override
  Future<BudgetSummary> budget(String id) async =>
      BudgetSummary.fromJson(await _api.get('budgets', query: {'id': id}));

  @override
  Future<void> saveBudget(BudgetDraft draft, {BudgetSummary? existing}) async {
    final id = existing?.id;
    await _api.send(
      id == null ? 'POST' : 'PATCH',
      'budgets',
      body: {
        'id': ?id,
        'amount_limit': draft.limit.toString(),
        if (existing?.period != draft.period) 'period_type': draft.period.name,
        if (draft.period == BudgetPeriod.custom) ...{
          'start_date': draft.startDate,
          'end_date': draft.endDate,
        },
        'category_id': draft.categoryId,
      },
    );
  }

  @override
  Future<void> deleteBudget(String id) async {
    await _api.send('DELETE', 'budgets', body: {'id': id});
  }

  @override
  Future<List<FinanceCategory>> historyCategories() async => [
    ...await _categories(TransactionKind.expense, includeInactive: true),
    ...await _categories(TransactionKind.income, includeInactive: true),
  ];

  @override
  Future<List<FinanceCategory>> categories(TransactionKind kind) =>
      watchCategories(kind).last;

  @override
  Stream<List<FinanceCategory>> watchCategories(TransactionKind kind) {
    final cache = _categoryCache;
    if (cache == null) return Stream.fromFuture(_categories(kind));
    return cache
        .watch(kind.name)
        .map(
          (rows) => [
            for (final row in rows)
              (
                id: row['id'] as String,
                name: row['name'] as String,
                kind: kind,
              ),
          ],
        );
  }

  Future<List<FinanceCategory>> _categories(
    TransactionKind kind, {
    bool includeInactive = false,
  }) async => [
    for (final row in await _api.list(
      'categories',
      query: {'type': kind.name, if (includeInactive) 'include_inactive': '1'},
    ))
      (id: row['id'] as String, name: row['name'] as String, kind: kind),
  ];

  @override
  Future<HistoryPageData> history(HistoryFilter filter, int page) async {
    final data = await _api.listPage(
      'transactions',
      page: page,
      query: {
        'wallet_id': ?filter.walletId,
        if (filter.category case final category?) ...{
          'category_id': category.id,
          'type': category.kind.name,
        },
        'start_date': ?filter.startDate,
        'end_date': ?filter.endDate,
        if (filter.search.isNotEmpty) 'search': filter.search,
      },
    );
    return (
      entries: data.rows.map(TransactionEntry.fromJson).toList(),
      hasMore: data.hasMore,
    );
  }

  @override
  Future<Ledger> load() async {
    final walletRows = await _api.list('wallets');
    final wallets = [
      for (final row in walletRows)
        if (row['is_active'] == true)
          Wallet(
            row['id'] as String,
            row['name'] as String,
            BigInt.parse(row['current_balance'] as String),
            isDefault: row['priority'] == 0,
          ),
    ];
    final txRows = await _api.list('transactions');
    final entries = [for (final row in txRows) TransactionEntry.fromJson(row)];
    return _lastLedger = Ledger(
      wallets,
      entries,
      BigInt.zero,
      inactiveWallets: [
        for (final row in walletRows)
          if (row['is_active'] != true)
            Wallet(
              row['id'] as String,
              row['name'] as String,
              decodeVnd(row['current_balance']),
            ),
      ],
    );
  }

  @override
  Future<Ledger> create({
    String? destinationWalletId,
    String? categoryId,
    String? idempotencyKey,
    required String category,
    required String walletId,
    required BigInt amount,
    required DateTime occurredAt,
    required String note,
  }) async {
    final response = await _api.send(
      'POST',
      destinationWalletId == null ? 'transactions' : 'transfers',
      headers: {'Idempotency-Key': idempotencyKey ?? newTransactionKey()},
      body: {
        'wallet_id': walletId,
        if (destinationWalletId != null)
          'destination_wallet_id': destinationWalletId
        else
          'type': amount.isNegative ? 'expense' : 'income',
        if (destinationWalletId == null && categoryId == null)
          'category': category
        else if (destinationWalletId == null)
          'category_id': categoryId,
        'amount': amount.toString(),
        'occurred_at': encodeVietnamTime(occurredAt),
        'note': note,
      },
    );
    unawaited(_categoryCache?.refreshWallets());
    final previous = _lastLedger;
    final entry = TransactionEntry.fromJson(response);
    final balances = {walletId: decodeVnd(response['wallet_current_balance'])};
    if (destinationWalletId != null) {
      balances[destinationWalletId] = decodeVnd(
        response['destination_wallet_current_balance'],
      );
    }
    if (previous == null ||
        !balances.keys.every(
          (id) => previous.wallets.any((wallet) => wallet.id == id),
        )) {
      return load();
    }
    final entries = [
      entry,
      ...previous.entries.where((row) => row.id != entry.id),
    ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    return _lastLedger = Ledger(
      [
        for (final wallet in previous.wallets)
          if (balances[wallet.id] case final confirmedBalance?)
            Wallet(
              wallet.id,
              wallet.name,
              confirmedBalance,
              isDefault: wallet.isDefault,
            )
          else
            wallet,
      ],
      entries,
      previous.budgetLimit,
      inactiveWallets: previous.inactiveWallets,
    );
  }
}

class FakeTransactionRepository implements TransactionRepository {
  @override
  Stream<List<FinanceCategory>> watchCategories(TransactionKind kind) =>
      categories(kind).asStream();

  FakeTransactionRepository({DateTime Function()? now}) {
    final today = vietnamTime((now ?? DateTime.now)());
    final yesterday = vietnamDateTime(
      DateTime.utc(today.year, today.month, today.day - 1),
      19,
      0,
    );
    _ledger = Ledger(
      [
        Wallet('cash', 'Tiền mặt', BigInt.from(420000), isDefault: true),
        Wallet('bank', 'Ngân hàng', BigInt.from(4500000)),
        Wallet('ewallet', 'Ví điện tử', BigInt.from(500000)),
      ],
      [
        TransactionEntry(
          id: '1',
          category: 'Ăn uống',
          walletId: 'cash',
          amount: BigInt.from(-45000),
          occurredAt: vietnamDateTime(today, 12, 35),
        ),
        TransactionEntry(
          id: '2',
          category: 'Lương',
          walletId: 'bank',
          amount: BigInt.from(4000000),
          occurredAt: vietnamDateTime(today, 9, 0),
        ),
        TransactionEntry(
          id: '3',
          category: 'Di chuyển',
          walletId: 'cash',
          amount: BigInt.from(-25000),
          occurredAt: vietnamDateTime(today, 8, 10),
        ),
        TransactionEntry(
          id: '4',
          category: 'Mua sắm',
          walletId: 'ewallet',
          amount: BigInt.from(-120000),
          occurredAt: yesterday,
        ),
        TransactionEntry(
          id: '5',
          category: 'Hóa đơn',
          walletId: 'bank',
          amount: BigInt.from(-1550000),
          occurredAt: vietnamDateTime(today, 7, 0),
        ),
      ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt)),
      BigInt.from(3000000),
    );
  }

  late Ledger _ledger;
  var _nextId = 6;

  @override
  Future<Ledger> load() async => _ledger;

  @override
  Future<List<BudgetSummary>> budgets() async => [
    ..._createdBudgets,
    ?_ledger.budgetFor(DateTime.now()),
  ];

  final List<BudgetSummary> _createdBudgets = [];
  var _nextBudgetId = 1;

  @override
  Future<BudgetSummary> budget(String id) async =>
      _createdBudgets.firstWhere((budget) => budget.id == id);

  @override
  Future<void> saveBudget(BudgetDraft draft, {BudgetSummary? existing}) async {
    final id = existing?.id;
    final updated = BudgetSummary(
      draft.categoryId ?? 'Tổng chi tiêu',
      BigInt.zero,
      draft.limit,
      id: id ?? 'budget-${_nextBudgetId++}',
      categoryId: draft.categoryId,
      period: draft.period,
      startDate: draft.startDate,
      endDate: draft.endDate,
    );
    if (id == null) {
      _createdBudgets.add(updated);
    } else {
      final index = _createdBudgets.indexWhere((budget) => budget.id == id);
      _createdBudgets[index] = updated;
    }
  }

  @override
  Future<void> deleteBudget(String id) async {
    _createdBudgets.removeWhere((budget) => budget.id == id);
  }

  @override
  Future<List<FinanceCategory>> historyCategories() async => [
    ...await categories(TransactionKind.expense),
    ...await categories(TransactionKind.income),
  ];

  @override
  Future<List<FinanceCategory>> categories(TransactionKind kind) async => [
    for (final name
        in kind == TransactionKind.expense
            ? expenseCategories
            : incomeCategories)
      (id: name, name: name, kind: kind),
  ];

  @override
  Future<HistoryPageData> history(HistoryFilter filter, int page) async {
    final query = filter.search.toLowerCase();
    final entries = _ledger.entries.where((entry) {
      final day = encodeVietnamTime(entry.occurredAt).substring(0, 10);
      return (filter.walletId == null ||
              filter.walletId == entry.walletId ||
              filter.walletId == entry.destinationWalletId) &&
          (filter.category == null ||
              (filter.category!.name == entry.category &&
                  filter.category!.kind == entry.kind)) &&
          (filter.startDate == null || day.compareTo(filter.startDate!) >= 0) &&
          (filter.endDate == null || day.compareTo(filter.endDate!) <= 0) &&
          (entry.category.toLowerCase().contains(query) ||
              entry.note.toLowerCase().contains(query));
    });
    final rows = entries.skip((page - 1) * 20).take(21).toList();
    return (entries: rows.take(20).toList(), hasMore: rows.length > 20);
  }

  @override
  Future<Ledger> create({
    String? destinationWalletId,
    String? categoryId,
    String? idempotencyKey,
    required String category,
    required String walletId,
    required BigInt amount,
    required DateTime occurredAt,
    required String note,
  }) async {
    final categories = amount.isNegative ? expenseCategories : incomeCategories;
    final transfer = destinationWalletId != null;
    if (amount == BigInt.zero ||
        amount.abs() > (BigInt.one << 63) - BigInt.one ||
        (!transfer && !categories.contains(category)) ||
        (transfer &&
            (amount.isNegative ||
                destinationWalletId == walletId ||
                !_ledger.wallets.any(
                  (wallet) => wallet.id == destinationWalletId,
                ))) ||
        !_ledger.wallets.any((wallet) => wallet.id == walletId)) {
      throw const FormatException('Giao dịch không hợp lệ.');
    }
    final entry = TransactionEntry.fromJson({
      'id': '${_nextId++}',
      'category': transfer ? 'Chuyển ví' : category,
      'destination_wallet_id': destinationWalletId,
      if (destinationWalletId != null)
        'destination_wallet_name': _ledger.wallets
            .firstWhere((wallet) => wallet.id == destinationWalletId)
            .name,
      'wallet_id': walletId,
      'amount': amount.toString(),
      'occurred_at': encodeVietnamTime(occurredAt),
      'note': note,
    });
    _ledger = Ledger(
      [
        for (final wallet in _ledger.wallets)
          if (wallet.id == walletId || wallet.id == destinationWalletId)
            Wallet(
              wallet.id,
              wallet.name,
              wallet.balance +
                  (transfer && wallet.id == walletId ? -amount : amount),
              isDefault: wallet.isDefault,
            )
          else
            wallet,
      ],
      [entry, ..._ledger.entries]
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt)),
      _ledger.budgetLimit,
    );
    return _ledger;
  }
}
