import 'package:flutter/material.dart';

import '../../models/auth/staff_account.dart';

Future<bool> showStaffResetPasswordDialog(
  BuildContext context, {
  required StaffAccount account,
  required Future<String?> Function(String password) onSave,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) =>
        _StaffResetPasswordDialog(account: account, onSave: onSave),
  );
  return saved == true;
}

class _StaffResetPasswordDialog extends StatefulWidget {
  const _StaffResetPasswordDialog({
    required this.account,
    required this.onSave,
  });
  final StaffAccount account;
  final Future<String?> Function(String password) onSave;

  @override
  State<_StaffResetPasswordDialog> createState() =>
      _StaffResetPasswordDialogState();
}

class _StaffResetPasswordDialogState extends State<_StaffResetPasswordDialog> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Mật khẩu nhập lại chưa khớp.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final message = await widget.onSave(_password.text);
    if (!mounted) return;
    if (message != null) {
      setState(() {
        _saving = false;
        _error = message;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Đặt lại mật khẩu · ${widget.account.fullName}'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('staff-reset-password'),
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Mật khẩu mới'),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('staff-reset-confirm'),
            controller: _confirm,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Nhập lại mật khẩu mới',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Color(0xFFB44141))),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: _saving ? null : _submit,
        child: Text(_saving ? 'Đang lưu…' : 'Lưu'),
      ),
    ],
  );
}
