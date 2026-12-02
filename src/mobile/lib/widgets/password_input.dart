import 'package:material_ui/material_ui.dart';

import '../design_system/app_theme.dart';

class PasswordInput extends StatefulWidget {
  const PasswordInput({
    super.key,
    required this.controller,
    required this.decoration,
    this.enabled = true,
    this.validator,
    this.onChanged,
    this.autofillHints,
  });

  final TextEditingController controller;
  final InputDecoration decoration;
  final bool enabled;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofillHints;

  @override
  State<PasswordInput> createState() => _PasswordInputState();
}

class _PasswordInputState extends State<PasswordInput> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    enabled: widget.enabled,
    obscureText: !_visible,
    autocorrect: false,
    enableSuggestions: false,
    validator: widget.validator,
    onChanged: widget.onChanged,
    autofillHints: widget.autofillHints,
    decoration: widget.decoration.copyWith(
      suffixIcon: IconButton(
        tooltip: _visible ? 'Ẩn mật khẩu' : 'Hiện mật khẩu',
        color: muted,
        iconSize: 20,
        icon: Icon(
          _visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        ),
        onPressed: widget.enabled
            ? () => setState(() => _visible = !_visible)
            : null,
      ),
    ),
  );
}
