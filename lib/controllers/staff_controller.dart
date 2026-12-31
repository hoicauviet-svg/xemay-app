import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/auth/staff_account.dart';
import '../models/repositories/auth_repository.dart';

class StaffController extends ChangeNotifier {
  StaffController(this.repository, this.actor);
  final AuthRepository repository;
  StaffAccount actor;
  List<StaffAccount> rows = const [];
  bool loading = true, _disposed = false;
  String? error;
  String search = '';
  Timer? _timer;
  int _request = 0;

  Future<void> load() async {
    if (_disposed) return;
    final request = ++_request;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await repository.list(search: search);
      if (_disposed || request != _request) return;
      rows = result;
      loading = false;
    } catch (_) {
      if (_disposed || request != _request) return;
      loading = false;
      error = 'Chưa tải được danh sách nhân viên. Vui lòng thử lại.';
    }
    notifyListeners();
  }

  void searchChanged(String value) {
    _timer?.cancel();
    search = value;
    _timer = Timer(const Duration(milliseconds: 300), () => unawaited(load()));
  }

  Future<String?> save(StaffDraft draft) async {
    try {
      await repository.save(draft, actor: actor);
      await load();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Chưa lưu được nhân viên. Vui lòng thử lại.';
    }
  }

  Future<String?> resetPassword(String accountId, String password) async {
    try {
      await repository.resetPassword(
        actor: actor,
        accountId: accountId,
        newPassword: password,
      );
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Chưa đặt lại được mật khẩu. Vui lòng thử lại.';
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
