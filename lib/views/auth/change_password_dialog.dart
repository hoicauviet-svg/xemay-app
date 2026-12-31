import 'package:flutter/material.dart';

import '../../models/auth/staff_account.dart';
import '../../models/repositories/auth_repository.dart';

Future<void> showChangePasswordDialog(
  BuildContext context, {
  required AuthRepository repository,
  required StaffAccount account,
}) async {
  final current = TextEditingController();
  final next = TextEditingController();
  final confirm = TextEditingController();
  String? error;
  var saving = false;
  await showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Đổi mật khẩu'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: current,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Mật khẩu hiện tại',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: next,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mật khẩu mới'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: confirm,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nhập lại mật khẩu mới',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: Color(0xFFB44141))),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: saving
                ? null
                : () async {
                    if (next.text != confirm.text) {
                      setState(() => error = 'Mật khẩu nhập lại chưa khớp.');
                      return;
                    }
                    setState(() {
                      saving = true;
                      error = null;
                    });
                    try {
                      await repository.changePassword(
                        account: account,
                        currentPassword: current.text,
                        newPassword: next.text,
                      );
                      if (context.mounted) Navigator.pop(context);
                    } on AuthException catch (e) {
                      setState(() {
                        saving = false;
                        error = e.message;
                      });
                    } catch (_) {
                      setState(() {
                        saving = false;
                        error = 'Chưa đổi được mật khẩu. Vui lòng thử lại.';
                      });
                    }
                  },
            child: Text(saving ? 'Đang lưu…' : 'Lưu'),
          ),
        ],
      ),
    ),
  );
  current.dispose();
  next.dispose();
  confirm.dispose();
}
