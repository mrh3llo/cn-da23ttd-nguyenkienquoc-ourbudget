import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../transactions/data/transaction_repository.dart';

import '../../../core/format/finance_format.dart';
import '../../../core/network/api_client.dart';
import '../../../design_system/app_theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../categories/data/category_cache.dart';

class FinanceDirectoryPage extends StatefulWidget {
  const FinanceDirectoryPage({super.key, this.wallets = false, this.pickType});

  final bool wallets;
  final String? pickType;

  @override
  State<FinanceDirectoryPage> createState() => _FinanceDirectoryPageState();
}

class _FinanceDirectoryPageState extends State<FinanceDirectoryPage> {
  late String _type = widget.pickType ?? 'expense';
  late final ApiClient _api = context.read<AuthController>().api;
  late final _cache = context.read<AuthController>().categoryCache!;
  String get _resource => widget.wallets ? CategoryCache.wallets : _type;
  late Stream<List<Map<String, dynamic>>> _items = _load();

  Stream<List<Map<String, dynamic>>> _load() => _cache.watch(_resource);

  Future<void> _afterMutation(String type) async {
    if (!mounted) return;
    await _cache.invalidate(widget.wallets ? CategoryCache.wallets : type);
    if (mounted) _reload();
  }

  void _reload() {
    setState(() {
      _items = _load();
    });
  }

  Future<void> _add() async {
    final type = _type;
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            _EntryForm(api: _api, wallets: widget.wallets, type: _type),
      ),
    );
    if (created == true) await _afterMutation(type);
  }

  Future<void> _edit(Map<String, dynamic> item) async {
    final type = _type;
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _EntryForm(
          api: _api,
          wallets: widget.wallets,
          type: _type,
          item: item,
        ),
      ),
    );
    if (updated == true) await _afterMutation(type);
  }

  Future<void> _changePriority(Map<String, dynamic> item, int count) async {
    final priority = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Độ ưu tiên của ví'),
        children: [
          for (var i = 0; i < count; i++)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, i),
              child: Text(i == 0 ? '1 · Mặc định' : 'Vị trí ${i + 1}'),
            ),
        ],
      ),
    );
    if (mounted && priority != null && priority != item['priority']) {
      await _setPriority(item, priority: priority);
    }
  }

  Future<void> _setPriority(Map<String, dynamic> item, {int? priority}) async {
    try {
      await _api.send(
        'PATCH',
        'wallets',
        body: {
          'id': item['id'],
          if (priority == null) 'is_default': true else 'priority': priority,
        },
      );
      await _afterMutation(_type);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_error(e))));
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(widget.wallets ? 'Xóa nguồn tiền' : 'Xóa danh mục'),
        content: Text('Bạn có chắc muốn xóa "${item['name']}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      try {
        final type = _type;
        await _api.send(
          'DELETE',
          widget.wallets ? 'wallets' : 'categories',
          body: {'id': item['id'], if (!widget.wallets) 'type': type},
        );
        await _afterMutation(type);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_error(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: () => Navigator.of(context).pop()),
      title: Text(
        widget.wallets
            ? 'Quản lý ví'
            : widget.pickType == null
            ? 'Danh mục'
            : _type == 'income'
            ? 'Chọn danh mục thu'
            : 'Chọn danh mục chi',
      ),
    ),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(spacing),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.wallets && widget.pickType == null) ...[
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'expense', label: Text('Chi tiêu')),
                  ButtonSegment(value: 'income', label: Text('Thu nhập')),
                ],
                selected: {_type},
                onSelectionChanged: (value) {
                  if (value.first == _type) return;
                  _type = value.first;
                  _reload();
                },
              ),
              const SizedBox(height: spacing),
            ],
            Expanded(
              child: StreamBuilder(
                key: ValueKey(_type),
                stream: _items,
                builder: (context, snapshot) {
                  if (!snapshot.hasData && !snapshot.hasError) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error(snapshot.error!)),
                          TextButton(
                            onPressed: _reload,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    );
                  }
                  final items = snapshot.data!;
                  if (items.isEmpty) {
                    return Center(
                      child: Text(
                        widget.wallets
                            ? 'Chưa có nguồn tiền.'
                            : 'Chưa có danh mục.',
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final subtitle = item['is_system'] == true
                          ? 'Danh mục hệ thống'
                          : 'Danh mục của bạn';
                      return Card(
                        child: ListTile(
                          title: Text(
                            widget.wallets
                                ? "Tên ví: ${item['name']}"
                                : item['name'] as String,
                          ),
                          subtitle: widget.wallets
                              ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text("Loại ví: ${item['category_name']}"),
                                    Text(
                                      'Số tiền: ${formatVnd(BigInt.parse(item['current_balance'] as String))}',
                                    ),
                                    if (item['is_active'] == true)
                                      Text(
                                        "Độ ưu tiên: ${(item['priority'] as int) + 1}",
                                      ),
                                    if (item['is_active'] != true)
                                      const Text(
                                        'Đã ngừng dùng',
                                        style: TextStyle(
                                          color: muted,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    if (item['is_active'] == true &&
                                        item['priority'] == 0)
                                      const Text(
                                        'Mặc định',
                                        style: TextStyle(
                                          color: primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                  ],
                                )
                              : Text(subtitle),
                          onTap: widget.pickType != null
                              ? () => Navigator.pop(context, (
                                  id: item['id'] as String,
                                  name: item['name'] as String,
                                  kind: TransactionKind.values.byName(_type),
                                ))
                              : (widget.wallets || item['is_system'] != true
                                    ? () => _edit(item)
                                    : null),
                          trailing: widget.wallets
                              ? PopupMenuButton<String>(
                                  onSelected: (val) {
                                    if (val == 'edit') _edit(item);
                                    if (val == 'default') {
                                      _setPriority(item);
                                    }
                                    if (val == 'priority') {
                                      _changePriority(
                                        item,
                                        items
                                            .where(
                                              (w) => w['is_active'] == true,
                                            )
                                            .length,
                                      );
                                    }
                                    if (val == 'delete') _delete(item);
                                  },
                                  itemBuilder: (context) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Chỉnh sửa'),
                                    ),
                                    if (item['is_active'] == true)
                                      const PopupMenuItem(
                                        value: 'priority',
                                        child: Text('Đổi độ ưu tiên'),
                                      ),
                                    if (item['is_active'] != true)
                                      const PopupMenuItem(
                                        value: 'default',
                                        child: Text('Kích hoạt lại'),
                                      )
                                    else if (item['priority'] != 0)
                                      const PopupMenuItem(
                                        value: 'default',
                                        child: Text('Đặt làm mặc định'),
                                      ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Xóa / Ngừng dùng'),
                                    ),
                                  ],
                                )
                              : widget.pickType == null
                              ? (item['is_system'] == true
                                    ? const Text(
                                        'Hệ thống',
                                        style: TextStyle(
                                          color: muted,
                                          fontSize: 12,
                                        ),
                                      )
                                    : PopupMenuButton<String>(
                                        onSelected: (val) {
                                          if (val == 'edit') _edit(item);
                                          if (val == 'delete') _delete(item);
                                        },
                                        itemBuilder: (context) => const [
                                          PopupMenuItem(
                                            value: 'edit',
                                            child: Text('Sửa danh mục'),
                                          ),
                                          PopupMenuItem(
                                            value: 'delete',
                                            child: Text('Xóa danh mục'),
                                          ),
                                        ],
                                      ))
                              : null,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            FilledButton(
              onPressed: _add,
              child: Text(
                widget.wallets
                    ? 'Thêm nguồn tiền'
                    : _type == 'income'
                    ? 'Thêm danh mục thu'
                    : 'Thêm danh mục chi',
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

String _error(Object error) => error is ApiException
    ? error.message
    : 'Không tải được dữ liệu. Vui lòng thử lại.';

class _EntryForm extends StatefulWidget {
  const _EntryForm({
    required this.api,
    required this.wallets,
    required this.type,
    this.item,
  });
  final ApiClient api;
  final bool wallets;
  final String type;
  final Map<String, dynamic>? item;

  @override
  State<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<_EntryForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.item?['name'] as String? ?? '',
  );
  late final _balance = TextEditingController(
    text:
        (widget.item?['opening_balance'] ??
                widget.item?['current_balance'] ??
                '0')
            .toString(),
  );
  late String? _walletType = widget.item?['category_id'] as String?;
  String? _message;
  bool _saving = false;
  late final _cache = context.read<AuthController>().categoryCache!;
  late Stream<List<Map<String, dynamic>>> _walletTypes = _cache.watch(
    CategoryCache.walletTypes,
  );

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving ||
        !_form.currentState!.validate() ||
        (widget.wallets && _walletType == null)) {
      return;
    }
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      final isEdit = widget.item != null;
      await widget.api.send(
        isEdit ? 'PATCH' : 'POST',
        widget.wallets ? 'wallets' : 'categories',
        body: {
          if (isEdit) 'id': widget.item!['id'],
          'name': _name.text.trim(),
          if (widget.wallets) ...{
            'category_id': _walletType,
            'opening_balance': BigInt.parse(_balance.text.trim()).toString(),
          } else
            'type': widget.type,
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = _error(error);
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          widget.item != null
              ? (widget.wallets ? 'Sửa nguồn tiền' : 'Sửa danh mục')
              : (widget.wallets
                    ? 'Thêm nguồn tiền'
                    : widget.type == 'income'
                    ? 'Thêm danh mục thu'
                    : 'Thêm danh mục chi'),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(spacing),
            children: [
              TextFormField(
                controller: _name,
                enabled: !_saving,
                maxLength: widget.wallets ? 100 : 150,
                decoration: InputDecoration(
                  labelText: widget.wallets ? 'Tên nguồn tiền' : 'Tên danh mục',
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Nhập tên.' : null,
              ),
              if (widget.wallets) ...[
                StreamBuilder(
                  stream: _walletTypes,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData && !snapshot.hasError) {
                      return const LinearProgressIndicator();
                    }
                    if (snapshot.hasError) {
                      return TextButton(
                        onPressed: () => setState(() {
                          _walletTypes = _cache.watch(
                            CategoryCache.walletTypes,
                          );
                        }),
                        child: Text('${_error(snapshot.error!)} Thử lại'),
                      );
                    }
                    final types = snapshot.data!;
                    final selection =
                        types.any((type) => type['id'] == _walletType)
                        ? _walletType
                        : null;
                    return DropdownButtonFormField<String>(
                      key: ValueKey(selection),
                      initialValue: selection,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Loại nguồn tiền',
                      ),
                      items: [
                        for (final type in types)
                          DropdownMenuItem(
                            value: type['id'] as String,
                            child: Text(type['name'] as String),
                          ),
                      ],
                      onChanged: _saving
                          ? null
                          : (value) => setState(() => _walletType = value),
                      validator: (value) =>
                          value == null ? 'Chọn loại nguồn tiền.' : null,
                    );
                  },
                ),
                const SizedBox(height: spacing),
                TextFormField(
                  controller: _balance,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    labelText: 'Số dư đầu kỳ (đ)',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                  ),
                  validator: (value) {
                    final input = value?.trim() ?? '';
                    final balance = BigInt.tryParse(input);
                    return !RegExp(r'^-?[0-9]{1,19}$').hasMatch(input) ||
                            balance == null ||
                            balance < BigInt.parse('-9223372036854775808') ||
                            balance > BigInt.parse('9223372036854775807')
                        ? 'Nhập số tiền nguyên hợp lệ.'
                        : null;
                  },
                ),
              ],
              const SizedBox(height: spacing),
              if (_message != null)
                Text(_message!, style: const TextStyle(color: expense)),
              FilledButton(
                onPressed: _saving || (widget.wallets && _walletType == null)
                    ? null
                    : _save,
                child: Text(_saving ? 'Đang lưu…' : 'Lưu'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
