import 'package:flutter/material.dart';

import '../../controllers/auth_controller.dart';

const _green = Color(0xFF176455);

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.controller, this.setup = false});
  final AuthController controller;
  final bool setup;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _username = TextEditingController();
  final _fullName = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false, _obscure = true, _remember = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _username.text = widget.controller.rememberedUsername;
  }

  @override
  void dispose() {
    _username.dispose();
    _fullName.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = widget.setup
        ? await widget.controller.setupAdmin(
            username: _username.text,
            fullName: _fullName.text,
            password: _password.text,
            confirmPassword: _confirm.text,
          )
        : await widget.controller.login(
            _username.text,
            _password.text,
            remember: _remember,
          );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Card(
          margin: const EdgeInsets.all(24),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.two_wheeler, color: _green, size: 36),
                const SizedBox(height: 12),
                Text(
                  widget.setup ? 'Tạo tài khoản quản trị' : 'Đăng nhập',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.setup
                      ? 'Lần đầu sử dụng, hãy tạo tài khoản quản trị để quản lý nhân viên và phân quyền.'
                      : 'Xe Máy Toàn Hợp',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF6E7D83)),
                ),
                const SizedBox(height: 24),
                if (widget.setup) ...[
                  TextField(
                    key: const ValueKey('setup-full-name'),
                    controller: _fullName,
                    decoration: const InputDecoration(labelText: 'Họ tên'),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 16),
                ],
                TextField(
                  key: const ValueKey('login-username'),
                  controller: _username,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.none,
                  decoration: const InputDecoration(labelText: 'Tên đăng nhập'),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey('login-password'),
                  controller: _password,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'Mật khẩu',
                    suffixIcon: IconButton(
                      tooltip: _obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  onSubmitted: (_) => widget.setup ? null : _submit(),
                ),
                if (widget.setup) ...[
                  const SizedBox(height: 16),
                  TextField(
                    key: const ValueKey('setup-confirm-password'),
                    controller: _confirm,
                    obscureText: _obscure,
                    decoration: const InputDecoration(
                      labelText: 'Nhập lại mật khẩu',
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                ] else ...[
                  CheckboxListTile(
                    key: const ValueKey('login-remember'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text('Lưu đăng nhập'),
                    value: _remember,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _remember = value ?? true),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: const TextStyle(color: Color(0xFFB44141)),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(
                    _busy
                        ? 'Đang xử lý…'
                        : widget.setup
                        ? 'Tạo tài khoản'
                        : 'Đăng nhập',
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
