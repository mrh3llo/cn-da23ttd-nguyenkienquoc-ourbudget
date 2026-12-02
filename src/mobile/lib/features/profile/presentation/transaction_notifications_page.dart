import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/format/finance_format.dart';
import '../../../design_system/app_theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../transactions/data/transaction_repository.dart';

String relativeNotificationTime(DateTime timestamp, DateTime now) {
  final elapsed = now.difference(timestamp);
  if (elapsed.inMinutes < 1) return 'Ngay bây giờ';
  if (elapsed.inHours < 1) return '${elapsed.inMinutes} phút trước';
  if (elapsed.inDays < 1) return '${elapsed.inHours} giờ trước';
  return '${elapsed.inDays} ngày trước';
}

class TransactionNotificationsPage extends StatefulWidget {
  const TransactionNotificationsPage({super.key, this.now = DateTime.now});

  final DateTime Function() now;

  @override
  State<TransactionNotificationsPage> createState() =>
      _TransactionNotificationsPageState();
}

class _TransactionNotificationsPageState
    extends State<TransactionNotificationsPage>
    with WidgetsBindingObserver {
  static const _storage = FlutterSecureStorage();
  late final AuthController _auth;
  late final String? _userId;
  String get _cacheKey => 'ourbudget_transactions_notifications_v1_$_userId';
  List<({TransactionEntry entry, DateTime timestamp})> _items = const [];
  Timer? _timer;
  late var _now = widget.now();
  bool _activeRoute = false;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthController>();
    _userId = _auth.user?['id'] as String?;
    WidgetsBinding.instance.addObserver(this);
    if (_userId != null) unawaited(_load(readCache: true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _activeRoute = ModalRoute.isCurrentOf(context) ?? true;
    _syncTimer(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _syncTimer(state);
    if (_timer != null && mounted) setState(() {});
  }

  void _syncTimer(AppLifecycleState? state) {
    if (!_activeRoute ||
        (state != null && state != AppLifecycleState.resumed)) {
      _timer?.cancel();
      _timer = null;
    } else if (_timer == null) {
      _now = widget.now();
      _timer = Timer.periodic(const Duration(seconds: 30), (_) {
        setState(() => _now = widget.now());
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  List<({TransactionEntry entry, DateTime timestamp})> _decode(
    List<Map<String, dynamic>> rows,
  ) => [
    for (final row in rows)
      (
        entry: TransactionEntry.fromJson(row),
        timestamp: DateTime.parse(
          (row['created_at'] ?? row['occurred_at']) as String,
        ),
      ),
  ];

  bool get _sameAccount => mounted && _auth.user?['id'] == _userId;

  Future<void> _load({bool readCache = false}) async {
    if (_loading || _userId == null) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    if (readCache) {
      try {
        final cache = await _storage.read(key: _cacheKey);
        if (cache != null && _sameAccount) {
          final rows = (jsonDecode(cache) as List).cast<Map<String, dynamic>>();
          setState(() => _items = _decode(rows));
        }
      } catch (_) {
        // A missing or unreadable cache does not block synchronization.
      }
    }
    if (!_sameAccount) return;
    try {
      final result = await _auth.api.listPage(
        'transactions',
        query: const {'sort': 'created_at'},
        page: 1,
      );
      if (!_sameAccount) return;
      final rows = [
        for (final row in result.rows)
          Map<String, dynamic>.of(row)..remove('note'),
      ];
      final items = _decode(rows);
      setState(() => _items = items);
      try {
        await _storage.write(key: _cacheKey, value: jsonEncode(rows));
      } on Exception {
        // Keep the synchronized items visible if local storage is unavailable.
      }
    } catch (_) {
      if (_sameAccount) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = context.select((AuthController auth) => auth.user?['id']);
    return Scaffold(
      appBar: AppBar(title: const Text('Thông báo')),
      body: userId == null || userId != _userId
          ? const Center(child: Text('Vui lòng đăng nhập để xem thông báo.'))
          : SafeArea(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(spacing),
                  children: [
                    if (_loading) const LinearProgressIndicator(),
                    if (_failed)
                      TextButton(
                        onPressed: _load,
                        child: const Text('Tải lại thông báo'),
                      ),
                    if (!_loading && !_failed && _items.isEmpty)
                      const Center(child: Text('Chưa có thông báo giao dịch.')),
                    for (final item in _items)
                      ListTile(
                        leading: Icon(switch (item.entry.kind) {
                          TransactionKind.income => Icons.south_west,
                          TransactionKind.expense => Icons.north_east,
                          TransactionKind.transfer => Icons.swap_horiz,
                        }),
                        title: Text(switch (item.entry.kind) {
                          TransactionKind.income =>
                            'Thu nhập · ${item.entry.category}',
                          TransactionKind.expense =>
                            'Chi tiêu · ${item.entry.category}',
                          TransactionKind.transfer => 'Chuyển ví',
                        }),
                        subtitle: Text(
                          relativeNotificationTime(item.timestamp, _now),
                        ),
                        trailing: Text(formatVnd(item.entry.amount.abs())),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
