import 'package:xemay_app/models/auth/staff_account.dart';
import 'package:xemay_app/models/repositories/auth_repository.dart';
import 'package:xemay_app/services/auth_session_store.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.signedIn = true,
    List<StaffAccount>? accounts,
    Map<String, String>? passwords,
    AuthSessionStore? sessionStore,
  }) : accounts = accounts == null ? [admin] : [...accounts],
       passwords = passwords ?? {admin.username: 'admin123'},
       sessionStore = sessionStore ?? MemoryAuthSessionStore() {
    if (signedIn && this.accounts.isNotEmpty) {
      current = this.accounts.first;
      this.sessionStore.save(
        SavedAuthSession(
          accountId: current!.id,
          token: 'test-session',
          username: current!.username,
        ),
      );
    }
  }

  factory FakeAuthRepository.signedInAdmin() => FakeAuthRepository();

  factory FakeAuthRepository.signedOut() => FakeAuthRepository(signedIn: false);

  factory FakeAuthRepository.empty() =>
      FakeAuthRepository(signedIn: false, accounts: const [], passwords: {});

  static const admin = StaffAccount(
    id: 'admin-1',
    username: 'admin',
    fullName: 'Quản trị kiểm thử',
    role: StaffRole.admin,
    active: true,
    permissions: {...StaffPermission.values},
  );

  final bool signedIn;
  final List<StaffAccount> accounts;
  final Map<String, String> passwords;
  final AuthSessionStore sessionStore;
  StaffAccount? current;
  bool closed = false;

  @override
  Future<void> seedAccounts() async {}

  @override
  Future<bool> hasAccounts() async => accounts.isNotEmpty;

  @override
  Future<String> rememberedUsername() => sessionStore.rememberedUsername();

  @override
  Future<StaffAccount?> restoreSession() async {
    final saved = await sessionStore.load();
    if (saved != null) {
      for (final account in accounts) {
        if (account.id == saved.accountId && account.active) return account;
      }
    }
    return signedIn ? current : null;
  }

  @override
  Future<StaffAccount> bootstrapAdmin({
    required String username,
    required String fullName,
    required String password,
  }) async {
    if (accounts.isNotEmpty) {
      throw const AuthException('Đã có tài khoản. Hãy đăng nhập.');
    }
    if (password.length < 6) {
      throw const AuthException('Mật khẩu phải có ít nhất 6 ký tự.');
    }
    final account = StaffAccount(
      id: 'admin-1',
      username: username.trim(),
      fullName: fullName.trim(),
      role: StaffRole.admin,
      active: true,
      permissions: StaffPermission.values.toSet(),
    );
    accounts.add(account);
    passwords[account.username] = password;
    current = account;
    await sessionStore.save(
      SavedAuthSession(
        accountId: account.id,
        token: 'test-session',
        username: account.username,
      ),
    );
    return account;
  }

  @override
  Future<StaffAccount> login(
    String username,
    String password, {
    bool remember = true,
  }) async {
    StaffAccount? match;
    for (final account in accounts) {
      if (account.username == username.trim()) {
        match = account;
      }
    }
    if (match == null || passwords[match.username] != password) {
      throw const AuthException('Tên đăng nhập hoặc mật khẩu không đúng.');
    }
    if (!match.active) throw const AuthException('Tài khoản đã bị khóa.');
    current = match;
    await sessionStore.rememberUsername(match.username);
    if (remember) {
      await sessionStore.save(
        SavedAuthSession(
          accountId: match.id,
          token: 'test-session',
          username: match.username,
        ),
      );
    } else {
      await sessionStore.clear();
      await sessionStore.rememberUsername(match.username);
    }
    return match;
  }

  @override
  Future<void> logout() async {
    current = null;
    await sessionStore.clear();
  }

  @override
  Future<List<StaffAccount>> list({String search = ''}) async {
    final term = search.trim().toLowerCase();
    return [
      for (final account in accounts)
        if (term.isEmpty ||
            account.fullName.toLowerCase().contains(term) ||
            account.username.toLowerCase().contains(term) ||
            account.phone.toLowerCase().contains(term) ||
            account.idNumber.toLowerCase().contains(term))
          account,
    ];
  }

  StaffAccount _fromDraft(StaffDraft draft, {required String id}) =>
      StaffAccount(
        id: id,
        username: draft.username.trim(),
        fullName: draft.fullName.trim(),
        role: draft.role,
        active: draft.active,
        permissions: draft.role == StaffRole.admin
            ? StaffPermission.values.toSet()
            : {...draft.permissions},
        phone: draft.phone.trim(),
        idNumber: draft.idNumber.trim(),
        address: draft.address.trim(),
        birthDate: draft.birthDate,
        photoBase64: draft.photoBase64,
        photoMime: draft.photoMime,
      );

  @override
  Future<StaffAccount> save(
    StaffDraft draft, {
    required StaffAccount actor,
  }) async {
    if (!actor.can(StaffPermission.employees)) {
      throw const AuthException('Bạn không có quyền quản lý nhân viên.');
    }
    if (draft.fullName.trim().isEmpty) {
      throw const AuthException('Vui lòng nhập họ tên nhân viên.');
    }
    final username = draft.username.trim();
    final duplicate = accounts.any(
      (account) => account.username == username && account.id != draft.id,
    );
    if (duplicate) throw const AuthException('Tên đăng nhập đã được dùng.');
    if (draft.id == null) {
      if (draft.password.length < 6) {
        throw const AuthException('Mật khẩu phải có ít nhất 6 ký tự.');
      }
      if (!actor.canAssignRole(draft.role)) {
        throw const AuthException(
          'Nhân viên không thể tạo tài khoản quản trị.',
        );
      }
      final account = _fromDraft(draft, id: 'staff-${accounts.length + 1}');
      accounts.add(account);
      passwords[account.username] = draft.password;
      return account;
    }
    final index = accounts.indexWhere((account) => account.id == draft.id);
    if (index < 0) throw const AuthException('Nhân viên không còn tồn tại.');
    final existing = accounts[index];
    if (!actor.canEditPermissionsOf(existing)) {
      final nextPermissions = draft.role == StaffRole.admin
          ? StaffPermission.values.toSet()
          : {...draft.permissions};
      if (draft.role != existing.role ||
          draft.active != existing.active ||
          nextPermissions.length != existing.permissions.length ||
          !nextPermissions.containsAll(existing.permissions)) {
        throw const AuthException(
          'Nhân viên không thể tự sửa quyền hoặc trạng thái của mình, cũng như của quản trị viên.',
        );
      }
      draft.role = existing.role;
      draft.permissions = {...existing.permissions};
      draft.active = existing.active;
    } else if (!actor.canAssignRole(draft.role)) {
      throw const AuthException('Nhân viên không thể cấp quyền quản trị.');
    }
    final updated = _fromDraft(draft, id: draft.id!);
    accounts[index] = updated;
    if (draft.password.trim().isNotEmpty) {
      if (!actor.canResetPasswordOf(existing)) {
        throw const AuthException(
          'Nhân viên không thể đặt lại mật khẩu của quản trị viên.',
        );
      }
      passwords[updated.username] = draft.password;
    }
    if (current?.id == updated.id) current = updated;
    return updated;
  }

  @override
  Future<void> changePassword({
    required StaffAccount account,
    required String currentPassword,
    required String newPassword,
  }) async {
    if (passwords[account.username] != currentPassword) {
      throw const AuthException('Mật khẩu hiện tại không đúng.');
    }
    if (newPassword.length < 6) {
      throw const AuthException('Mật khẩu phải có ít nhất 6 ký tự.');
    }
    passwords[account.username] = newPassword;
  }

  @override
  Future<void> resetPassword({
    required StaffAccount actor,
    required String accountId,
    required String newPassword,
  }) async {
    if (!actor.can(StaffPermission.employees)) {
      throw const AuthException('Bạn không có quyền quản lý nhân viên.');
    }
    if (newPassword.length < 6) {
      throw const AuthException('Mật khẩu phải có ít nhất 6 ký tự.');
    }
    StaffAccount? match;
    for (final account in accounts) {
      if (account.id == accountId) match = account;
    }
    if (match == null) {
      throw const AuthException('Nhân viên không còn tồn tại.');
    }
    if (!actor.canResetPasswordOf(match)) {
      throw const AuthException(
        'Nhân viên không thể đặt lại mật khẩu của quản trị viên.',
      );
    }
    passwords[match.username] = newPassword;
    final saved = await sessionStore.load();
    if (saved?.accountId == accountId) await sessionStore.clear();
  }

  @override
  Future<void> close() async {
    closed = true;
  }
}
