import 'package:flutter/foundation.dart';

import '../models/auth/staff_account.dart';
import '../models/repositories/auth_repository.dart';
import '../services/staff_actor.dart';

class AuthController extends ChangeNotifier {
  AuthController(this.repository);
  final AuthRepository repository;

  bool loading = true, needsSetup = false, _disposed = false;
  String? error;
  String rememberedUsername = '';
  StaffAccount? user;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await repository.seedAccounts();
      if (_disposed) return;
      needsSetup = !await repository.hasAccounts();
      if (_disposed) return;
      rememberedUsername = await repository.rememberedUsername();
      _setUser(needsSetup ? null : await repository.restoreSession());
      loading = false;
    } catch (_) {
      if (_disposed) return;
      loading = false;
      error = 'Chưa kết nối được dữ liệu đăng nhập. Vui lòng thử lại.';
    }
    notifyListeners();
  }

  Future<String?> setupAdmin({
    required String username,
    required String fullName,
    required String password,
    required String confirmPassword,
  }) async {
    if (password != confirmPassword) return 'Mật khẩu nhập lại chưa khớp.';
    try {
      _setUser(
        await repository.bootstrapAdmin(
          username: username,
          fullName: fullName,
          password: password,
        ),
      );
      rememberedUsername = user?.username ?? username.trim();
      needsSetup = false;
      error = null;
      notifyListeners();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Chưa tạo được tài khoản quản trị. Vui lòng thử lại.';
    }
  }

  Future<String?> login(
    String username,
    String password, {
    bool remember = true,
  }) async {
    try {
      _setUser(await repository.login(username, password, remember: remember));
      rememberedUsername = user?.username ?? username.trim();
      error = null;
      notifyListeners();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Chưa đăng nhập được. Vui lòng thử lại.';
    }
  }

  Future<void> logout() async {
    try {
      await repository.logout();
    } catch (_) {}
    _setUser(null);
    notifyListeners();
  }

  Future<void> refreshUser() async {
    final current = user;
    if (current == null) return;
    final rows = await repository.list();
    StaffAccount? match;
    for (final row in rows) {
      if (row.id == current.id) match = row;
    }
    if (match == null || !match.active) {
      _setUser(null);
    } else {
      _setUser(match);
    }
    notifyListeners();
  }

  void _setUser(StaffAccount? account) {
    user = account;
    StaffActor.current = account;
  }

  @override
  void dispose() {
    _disposed = true;
    if (StaffActor.current?.id == user?.id) StaffActor.current = null;
    super.dispose();
  }
}
