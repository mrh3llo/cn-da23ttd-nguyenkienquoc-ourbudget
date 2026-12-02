import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';

typedef _Snapshot = ({String version, List<Map<String, dynamic>> items});

class CategoryCache {
  CategoryCache(this._api, this.accountId, this._isCurrent);

  final ApiClient _api;
  final String accountId;
  final bool Function() _isCurrent;
  static const _storage = FlutterSecureStorage();
  final _local = <String, Future<_Snapshot?>>{};
  final _pending = <String, Future<_Snapshot>>{};
  final _checked = <String, DateTime>{};
  static const wallets = 'wallets';
  static const walletTypes = 'wallet-categories';
  static const _walletResources = {wallets, walletTypes};
  final _walletWrites = <String, Future<void>>{};
  bool _walletsCleared = false;

  bool _canSync(String type) =>
      _isCurrent() && !(_walletsCleared && _walletResources.contains(type));

  String _key(String type) {
    final scope = jsonEncode([_api.config.baseUrl, accountId, type]);
    return 'ourbudget_categories_v1_${base64Url.encode(utf8.encode(scope))}';
  }

  _Snapshot _decode(Map<String, dynamic> data) {
    final items = data['items'];
    final version = data['version'];
    if (items is! List ||
        data['count'] != items.length ||
        version is! String ||
        items.any(
          (row) =>
              row is! Map<String, dynamic> ||
              row['id'] is! String ||
              row['name'] is! String,
        )) {
      throw const FormatException('Danh mục không hợp lệ.');
    }
    return (
      version: version,
      items: List.unmodifiable(items.cast<Map<String, dynamic>>()),
    );
  }

  Future<_Snapshot?> _read(String type) async {
    try {
      final raw = await _storage.read(key: _key(type));
      return raw == null
          ? null
          : _decode(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Stream<List<Map<String, dynamic>>> watch(String type) async* {
    if (!_canSync(type)) return;
    final cached = await (_local[type] ??= _read(type));
    if (!_canSync(type)) return;
    if (cached != null) yield cached.items;
    if (!_canSync(type)) return;
    final checked = _checked[type];
    if (cached != null &&
        type != wallets &&
        checked != null &&
        DateTime.now().difference(checked) < const Duration(seconds: 30)) {
      final latest = await _local[type];
      if (_canSync(type) &&
          latest != null &&
          latest.version != cached.version) {
        yield latest.items;
      }
      return;
    }
    try {
      final current = await (_pending[type] ??= _sync(type).whenComplete(() {
        _pending.remove(type);
      }));
      if (_canSync(type) &&
          (cached == null ||
              current.version != cached.version ||
              current.items.length != cached.items.length)) {
        yield current.items;
      }
    } on Exception {
      if (cached == null && _canSync(type)) rethrow;
    }
  }

  Future<_Snapshot> _sync(String type) async {
    final cached = await _local[type];
    _checkAccount(type);
    final isWallet = _walletResources.contains(type);
    final resource = isWallet ? type : 'categories';
    final query = {if (!isWallet) 'type': type};
    if (cached != null) {
      final summary = await _api.get(
        resource,
        query: {...query, 'sync': 'summary'},
      );
      _checkAccount(type);
      if (summary['count'] == cached.items.length &&
          summary['version'] == cached.version) {
        _checked[type] = DateTime.now();
        return cached;
      }
    }
    final data = await _api.get(
      resource,
      query: {...query, 'sync': 'snapshot'},
    );
    _checkAccount(type);
    final updated = _decode(data);
    _local[type] = Future.value(updated);
    _checked[type] = DateTime.now();
    try {
      final write = _storage.write(key: _key(type), value: jsonEncode(data));
      if (isWallet) _walletWrites[type] = write;
      await write;
    } on Exception {
      // The in-memory copy remains available when device storage is unavailable.
    } finally {
      _walletWrites.remove(type);
    }
    return updated;
  }

  void _checkAccount(String type) {
    if (!_canSync(type)) {
      throw const FormatException('Phiên tài khoản đã thay đổi.');
    }
  }

  Future<void> invalidate(String type) async {
    try {
      await _pending[type];
    } catch (_) {
      // Keep the last successful snapshot when synchronization fails.
    }
    _checked.remove(type);
  }

  Future<void> refreshWallets() async {
    await invalidate(wallets);
    try {
      await watch(wallets).drain<void>();
    } on Exception {
      // A committed transaction can outlive a failed cache refresh.
    }
  }

  Future<void> clearWallets() async {
    if (_walletsCleared) return;
    _walletsCleared = true;
    await Future.wait(
      _walletResources.map((type) async {
        _local.remove(type);
        _checked.remove(type);
        try {
          await _walletWrites[type];
        } on Exception {
          // Attempt deletion even if the pending write failed.
        }
        await _storage.delete(key: _key(type));
      }),
    );
  }
}
