import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_failure.dart';
import '../data/transaction_repository.dart';

class LedgerViewModel extends ChangeNotifier {
  LedgerViewModel(this._repository);

  final TransactionRepository _repository;
  Ledger? ledger;
  ApiFailure? failure;
  bool loading = false;
  bool saving = false;
  ApiException? saveFailure;
  List<BudgetSummary> budgets = const [];
  bool loadingBudgets = false;
  bool budgetLoadFailed = false;
  int _budgetRequest = 0;
  bool _disposed = false;

  BudgetSummary? get homeBudget =>
      budgets.where((budget) => budget.isCurrent).firstOrNull;

  Future<void> refreshBudgets() async {
    if (_disposed) return;
    final request = ++_budgetRequest;
    loadingBudgets = true;
    budgetLoadFailed = false;
    notifyListeners();
    try {
      final updated = await _repository.budgets();
      if (!_disposed && request == _budgetRequest) budgets = updated;
    } on Exception {
      if (!_disposed && request == _budgetRequest) budgetLoadFailed = true;
    } finally {
      if (!_disposed && request == _budgetRequest) {
        loadingBudgets = false;
        notifyListeners();
      }
    }
  }

  Future<void> createBudget({
    required BigInt limit,
    required String period,
    required String startDate,
    required String endDate,
    String? categoryId,
  }) async {
    await _repository.createBudget(
      limit: limit,
      period: period,
      startDate: startDate,
      endDate: endDate,
      categoryId: categoryId,
    );
    await refreshBudgets();
  }

  Future<void> deleteBudget(String id) async {
    await _repository.deleteBudget(id);
    await refreshBudgets();
  }

  Future<HistoryPageData> history(HistoryFilter filter, int page) =>
      _repository.history(filter, page);
  Future<List<FinanceCategory>> historyCategories() =>
      _repository.historyCategories();

  Stream<List<FinanceCategory>> watchCategories(TransactionKind kind) =>
      _repository.watchCategories(kind);

  Future<void> load() async {
    if (loading || saving) return;
    loading = true;
    failure = null;
    unawaited(refreshBudgets());
    try {
      ledger = await _repository.load();
    } on Exception {
      failure = ApiFailure.unavailable;
    } finally {
      loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> save({
    String? destinationWalletId,
    String? categoryId,
    String? idempotencyKey,
    required String category,
    required String walletId,
    required BigInt amount,
    required DateTime occurredAt,
    required String note,
  }) async {
    if (saving || loading) return false;
    saving = true;
    saveFailure = null;
    notifyListeners();
    try {
      ledger = await _repository.create(
        destinationWalletId: destinationWalletId,
        categoryId: categoryId,
        idempotencyKey: idempotencyKey,
        category: category,
        walletId: walletId,
        amount: amount,
        occurredAt: occurredAt,
        note: note,
      );
      failure = null;
      unawaited(refreshBudgets());
      return true;
    } on ApiException catch (error) {
      saveFailure = error;
      return false;
    } on Exception {
      return false;
    } finally {
      saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
