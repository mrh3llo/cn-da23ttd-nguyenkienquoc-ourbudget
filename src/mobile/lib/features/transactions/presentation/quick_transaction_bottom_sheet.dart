import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/format/finance_format.dart';
import '../../../design_system/app_theme.dart';
import '../../../widgets/ledger_cards.dart';
import '../data/transaction_repository.dart';
import 'ledger_view_model.dart';

class QuickTransactionBottomSheet extends StatefulWidget {
  const QuickTransactionBottomSheet({
    super.key,
    required this.wallets,
    required this.loadCategories,
    this.pickCategory,
  });

  final List<Wallet> wallets;
  final Future<List<FinanceCategory>> Function(TransactionKind) loadCategories;
  final Future<FinanceCategory?> Function(TransactionKind)? pickCategory;

  @override
  State<QuickTransactionBottomSheet> createState() =>
      _QuickTransactionBottomSheetState();
}

class _QuickTransactionBottomSheetState
    extends State<QuickTransactionBottomSheet> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  var _kind = TransactionKind.expense;
  Future<List<FinanceCategory>>? _categories;
  String? _category;
  String? _categoryId;
  ({
    String key,
    String category,
    String? categoryId,
    String walletId,
    String? destinationWalletId,
    BigInt amount,
    DateTime occurredAt,
    String note,
  })?
  _pending;
  late String _walletId = widget.wallets
      .firstWhere(
        (wallet) => wallet.isDefault,
        orElse: () => widget.wallets.first,
      )
      .id;
  DateTime? _occurredAt;
  String? _destinationWalletId;
  bool _optional = false;
  String? _saveError;

  Future<void> _chooseTime() async {
    final local = vietnamTime(_occurredAt ?? DateTime.now());
    final day = await showDatePicker(
      context: context,
      initialDate: DateTime(local.year, local.month, local.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: local.hour, minute: local.minute),
    );
    if (time == null || !mounted) return;
    setState(() => _occurredAt = vietnamDateTime(day, time.hour, time.minute));
  }

  Future<void> _save() async {
    final model = context.read<LedgerViewModel>();
    if (model.saving || model.loading) return;
    if (_pending == null) {
      if (!_form.currentState!.validate()) return;
      final value = decodeVnd(_amount.text.replaceAll('.', ''));
      _pending = (
        key: newTransactionKey(),
        category: _kind == TransactionKind.transfer ? 'Chuyển ví' : _category!,
        categoryId: _categoryId,
        walletId: _walletId,
        destinationWalletId: _kind == TransactionKind.transfer
            ? _destinationWalletId
            : null,
        amount: _kind == TransactionKind.expense ? -value : value,
        occurredAt: _occurredAt ?? DateTime.now(),
        note: _note.text.trim(),
      );
    }
    final request = _pending!;
    setState(() => _saveError = null);
    final saved = await model.save(
      category: request.category,
      categoryId: request.categoryId,
      idempotencyKey: request.key,
      walletId: request.walletId,
      destinationWalletId: request.destinationWalletId,
      amount: request.amount,
      occurredAt: request.occurredAt,
      note: request.note,
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, true);
      return;
    }
    final error = model.saveFailure;
    final uncertain =
        error != null && (error.status == 0 || error.status >= 500);
    setState(() {
      if (!uncertain) {
        _pending = null;
      } else {
        _occurredAt = request.occurredAt;
        _optional = true;
      }
      _saveError = uncertain
          ? 'Chưa xác định được kết quả. Hãy gửi lại giao dịch này.'
          : error?.message ?? 'Chưa lưu được giao dịch. Vui lòng thử lại.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final saving = context.select((LedgerViewModel model) => model.saving);
    final locked = saving || _pending != null;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: !locked,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(spacing),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Giao dịch mới',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 20,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Đóng',
                        onPressed: locked ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  SegmentedButton<TransactionKind>(
                    showSelectedIcon: false,
                    segments: [
                      const ButtonSegment(
                        value: TransactionKind.expense,
                        label: Text('Chi tiêu'),
                      ),
                      const ButtonSegment(
                        value: TransactionKind.income,
                        label: Text('Thu nhập'),
                      ),
                      if (widget.wallets.length > 1)
                        const ButtonSegment(
                          value: TransactionKind.transfer,
                          label: Text('Chuyển ví'),
                        ),
                    ],
                    selected: {_kind},
                    onSelectionChanged: locked
                        ? null
                        : (values) {
                            if (values.first == _kind) return;
                            setState(() {
                              _kind = values.first;
                              _category = null;
                              _categoryId = null;
                              _categories = null;
                            });
                          },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('transaction-amount'),
                    controller: _amount,
                    autofocus: true,
                    enabled: !locked,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontFeatures: numeric),
                    decoration: const InputDecoration(
                      labelText: 'Số tiền',
                      suffixText: 'đ',
                    ),
                    inputFormatters: [
                      TextInputFormatter.withFunction((old, next) {
                        if (!RegExp(r'^[0-9.]*$').hasMatch(next.text)) {
                          return old;
                        }
                        final digits = next.text.replaceAll('.', '');
                        if (digits.isEmpty) return TextEditingValue.empty;
                        final formatted = formatVnd(BigInt.parse(digits));
                        final text = formatted.substring(
                          0,
                          formatted.length - 2,
                        );
                        return TextEditingValue(
                          text: text,
                          selection: TextSelection.collapsed(
                            offset: text.length,
                          ),
                        );
                      }),
                    ],
                    validator: (value) {
                      final amount = BigInt.tryParse(
                        (value ?? '').replaceAll('.', ''),
                      );
                      if (amount == null || amount <= BigInt.zero) {
                        return 'Nhập số tiền lớn hơn 0 đ.';
                      }
                      final limit = BigInt.one << 63;
                      if (amount > limit ||
                          (_kind != TransactionKind.expense &&
                              amount == limit)) {
                        return 'Số tiền vượt giới hạn.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  if (_kind != TransactionKind.transfer) ...[
                    const Text('Danh mục'),
                    if (widget.pickCategory != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.category_outlined, size: 18),
                          onPressed: locked
                              ? null
                              : () async {
                                  final selected = await widget.pickCategory!(
                                    _kind,
                                  );
                                  if (mounted) {
                                    setState(() {
                                      _categories = null;
                                      if (selected != null) {
                                        _category = selected.name;
                                        _categoryId = selected.id;
                                      }
                                    });
                                  }
                                },
                          label: Text(
                            _category ?? 'Chọn danh mục từ danh sách',
                          ),
                        ),
                      ),
                    FormField<String>(
                      key: ValueKey((_kind, _categoryId)),
                      initialValue: _category,
                      validator: (value) =>
                          _category == null ? 'Hãy chọn danh mục.' : null,
                      builder: (field) => LayoutBuilder(
                        builder: (context, constraints) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FutureBuilder<List<FinanceCategory>>(
                                future: _categories ??= widget.loadCategories(
                                  _kind,
                                ),
                                builder: (context, snapshot) {
                                  if (snapshot.connectionState !=
                                      ConnectionState.done) {
                                    return const LinearProgressIndicator();
                                  }
                                  if (snapshot.hasError) {
                                    return TextButton(
                                      onPressed: locked
                                          ? null
                                          : () => setState(
                                              () => _categories = null,
                                            ),
                                      child: const Text('Tải lại danh mục'),
                                    );
                                  }
                                  return Row(
                                    spacing: 4,
                                    children: [
                                      for (final category
                                          in snapshot.data!.take(3))
                                        Expanded(
                                          child: FilterChip(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 8,
                                            ),
                                            labelPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 2,
                                                ),
                                            label: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  categoryIcon(category.name),
                                                  size: 18,
                                                  color: primary,
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  category.name,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            selected:
                                                _categoryId == category.id,
                                            showCheckmark: false,
                                            onSelected: locked
                                                ? null
                                                : (_) {
                                                    field.didChange(
                                                      category.name,
                                                    );
                                                    setState(() {
                                                      _category = category.name;
                                                      _categoryId = category.id;
                                                    });
                                                  },
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                              if (field.errorText case final error?)
                                Text(
                                  error,
                                  style: const TextStyle(color: expense),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  DropdownButtonFormField<String>(
                    initialValue: _walletId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: _kind == TransactionKind.transfer
                          ? 'Ví nguồn'
                          : 'Nguồn tiền',
                    ),
                    items: [
                      for (final wallet in widget.wallets)
                        DropdownMenuItem(
                          value: wallet.id,
                          child: Text(
                            wallet.isDefault
                                ? '${wallet.name} · Mặc định'
                                : wallet.name,
                          ),
                        ),
                    ],
                    onChanged: locked
                        ? null
                        : (id) => setState(() {
                            _walletId = id!;
                            if (_destinationWalletId == id) {
                              _destinationWalletId = null;
                            }
                          }),
                  ),
                  if (_kind == TransactionKind.transfer) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: ValueKey(_walletId),
                      initialValue: _destinationWalletId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Ví đích'),
                      items: [
                        for (final wallet in widget.wallets)
                          if (wallet.id != _walletId)
                            DropdownMenuItem(
                              value: wallet.id,
                              child: Text(wallet.name),
                            ),
                      ],
                      onChanged: locked
                          ? null
                          : (id) => _destinationWalletId = id,
                      validator: (value) =>
                          value == null ? 'Hãy chọn ví đích.' : null,
                    ),
                  ],
                  TextButton(
                    onPressed: locked
                        ? null
                        : () => setState(() => _optional = !_optional),
                    child: Text(
                      _optional
                          ? 'Ẩn tùy chọn'
                          : 'Thêm ghi chú hoặc đổi ngày giờ',
                    ),
                  ),
                  if (_optional) ...[
                    TextField(
                      controller: _note,
                      enabled: !locked,
                      decoration: const InputDecoration(labelText: 'Ghi chú'),
                    ),
                    TextButton(
                      onPressed: locked ? null : _chooseTime,
                      child: Text(
                        _occurredAt == null
                            ? 'Ngày giờ: Hiện tại'
                            : '${displayDate(_occurredAt!)} · ${displayTime(_occurredAt!)}',
                      ),
                    ),
                  ],
                  if (_saveError case final error?)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        style: const TextStyle(color: expense),
                      ),
                    ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: saving ? null : _save,
                    child: Text(
                      saving
                          ? 'Đang lưu…'
                          : _pending != null
                          ? 'Thử lại'
                          : 'Lưu giao dịch',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }
}
