import '../auth/staff_account.dart';

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class AuthRepository {
  Future<void> seedAccounts();
  Future<bool> hasAccounts();
  Future<StaffAccount?> restoreSession();
  Future<String> rememberedUsername();
  Future<StaffAccount> bootstrapAdmin({
    required String username,
    required String fullName,
    required String password,
  });
  Future<StaffAccount> login(
    String username,
    String password, {
    bool remember = true,
  });
  Future<void> logout();
  Future<List<StaffAccount>> list({String search = ''});
  Future<StaffAccount> save(StaffDraft draft, {required StaffAccount actor});
  Future<void> changePassword({
    required StaffAccount account,
    required String currentPassword,
    required String newPassword,
  });
  Future<void> resetPassword({
    required StaffAccount actor,
    required String accountId,
    required String newPassword,
  });
  Future<void> close();
}
