import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../design_system/app_theme.dart';
import '../../../widgets/password_input.dart';
import '../../auth/presentation/auth_controller.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _fields = List.generate(3, (_) => TextEditingController());
  bool _submitted = false;
  bool _saving = false;
  String? _serverError;
  int? _serverField;

  List<String?> get _validation => [
    if (_fields[0].text.isEmpty) 'Nhập mật khẩu hiện tại.' else null,
    if (_fields[1].text.length < 8)
      'Mật khẩu mới cần ít nhất 8 ký tự.'
    else if (_fields[1].text == _fields[0].text)
      'Mật khẩu mới phải khác mật khẩu hiện tại.'
    else
      null,
    if (_fields[2].text.isEmpty)
      'Nhập lại mật khẩu mới.'
    else if (_fields[1].text != _fields[2].text)
      'Hai mật khẩu mới không khớp.'
    else
      null,
  ];

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _submitted = true;
      _serverError = null;
      _serverField = null;
    });
    if (_validation.any((message) => message != null)) return;
    final repository = context.read<AuthController>().repository;
    setState(() => _saving = true);
    try {
      await repository.changePassword(_fields[0].text, _fields[1].text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('Đã đổi mật khẩu.')));
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        switch (error.code) {
          case 'invalid_credentials':
          case 'current_password_mismatch':
          case 'reauthentication_not_valid':
            _serverField = 0;
            _serverError = 'Mật khẩu hiện tại không đúng.';
          case 'weak_password':
          case 'same_password':
            _serverField = 1;
            _serverError = 'Mật khẩu mới không đáp ứng yêu cầu bảo mật.';
          case 'reauthentication_needed':
          case 'session_not_found':
            _serverError = 'Hãy đăng nhập lại rồi thử đổi mật khẩu.';
          default:
            _serverError = 'Chưa đổi được mật khẩu. Vui lòng thử lại.';
        }
      });
    } on Exception {
      if (mounted) {
        setState(
          () => _serverError = 'Không kết nối được dịch vụ. Vui lòng thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const labels = [
      'Mật khẩu hiện tại',
      'Mật khẩu mới',
      'Nhập lại mật khẩu mới',
    ];
    final errors = _submitted ? _validation : const <String?>[null, null, null];
    final message = errors.whereType<String>().firstOrNull ?? _serverError;
    final border = Theme.of(context).inputDecorationTheme.border!;
    final errorBorder = border.copyWith(
      borderSide: const BorderSide(color: expense),
    );
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Đổi mật khẩu')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(spacing),
            children: [
              for (var i = 0; i < labels.length; i++) ...[
                PasswordInput(
                  controller: _fields[i],
                  enabled: !_saving,
                  onChanged: (_) => setState(() {
                    if (_serverField == null || _serverField == i) {
                      _serverError = null;
                      _serverField = null;
                    }
                  }),
                  decoration: InputDecoration(
                    labelText: labels[i],
                    enabledBorder: errors[i] != null || _serverField == i
                        ? errorBorder
                        : null,
                    focusedBorder: errors[i] != null || _serverField == i
                        ? errorBorder.copyWith(
                            borderSide: const BorderSide(
                              color: expense,
                              width: 2,
                            ),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: spacing),
              ],
              if (message != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(message, style: const TextStyle(color: expense)),
                ),
                const SizedBox(height: spacing),
              ],
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Đang đổi mật khẩu…' : 'Xác nhận'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
