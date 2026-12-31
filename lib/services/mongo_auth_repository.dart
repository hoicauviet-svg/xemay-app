import 'dart:convert';
import 'dart:math';

import 'package:mongo_dart/mongo_dart.dart';

import '../core/config/database_config.dart';
import '../models/auth/staff_account.dart';
import '../models/repositories/auth_repository.dart';
import 'auth_session_store.dart';
import 'mongo_sync_journal.dart';
import 'password_hasher.dart';
import 'staff_actor.dart';

class MongoAuthRepository implements AuthRepository {
  MongoAuthRepository({String? uri, AuthSessionStore? sessionStore})
    : _db = SyncTrackedDb(uri ?? DatabaseConfig.mongoUri),
      _sessionStore = sessionStore ?? FileAuthSessionStore();
  final Db _db;
  final AuthSessionStore _sessionStore;
  Future<void>? _opening;

  Future<void> _connect() =>
      _opening ??= _open().whenComplete(() => _opening = null);
  Future<void> _open() async {
    if (!_db.isConnected) await _db.open(writeConcern: WriteConcern.journaled);
  }

  DbCollection get _accounts => _db.collection('NhanVien');

  Map<String, dynamic> _aliveFilter([Map<String, dynamic>? extra]) => {
    'DaXoa': {r'$ne': true},
    ...?extra,
  };

  Future<Map<String, dynamic>?> _findUsername(String username) async {
    final term = username.trim();
    if (term.isEmpty) return null;
    return _accounts.findOne(_aliveFilter({'TenDangNhap': term}));
  }

  void _validateCredentials(
    String username,
    String password, {
    bool requirePassword = true,
  }) {
    final name = username.trim();
    if (name.length < 3 || name.length > 32) {
      throw const AuthException('Tên đăng nhập phải từ 3 đến 32 ký tự.');
    }
    if (!RegExp(r'^[A-Za-z0-9._]+$').hasMatch(name)) {
      throw const AuthException(
        'Tên đăng nhập chỉ gồm chữ, số, dấu chấm hoặc gạch dưới.',
      );
    }
    if (requirePassword && password.length < 6) {
      throw const AuthException('Mật khẩu phải có ít nhất 6 ký tự.');
    }
  }

  void _validateProfile(StaffDraft draft) {
    final phone = draft.phone.replaceAll(RegExp(r'[\s.\-]'), '');
    if (phone.isNotEmpty && !RegExp(r'^\d{8,15}$').hasMatch(phone)) {
      throw const AuthException('Số điện thoại không hợp lệ.');
    }
    final idNumber = draft.idNumber.trim();
    if (idNumber.isNotEmpty && !RegExp(r'^\d{9}(\d{3})?$').hasMatch(idNumber)) {
      throw const AuthException('Số CMND phải gồm 9 hoặc 12 chữ số.');
    }
    final birth = draft.birthDate;
    if (birth != null) {
      final today = DateTime.now();
      final day = DateTime(today.year, today.month, today.day);
      if (birth.isAfter(day)) {
        throw const AuthException('Ngày sinh không được sau ngày hiện tại.');
      }
    }
    if (draft.photoBase64.trim().isNotEmpty) {
      try {
        final bytes = base64Decode(draft.photoBase64);
        if (bytes.length > 1500000) {
          throw const AuthException('Ảnh hồ sơ cần nhỏ hơn 1,5 MB.');
        }
      } on AuthException {
        rethrow;
      } catch (_) {
        throw const AuthException('Ảnh hồ sơ không đọc được.');
      }
    }
  }

  Map<String, dynamic> _profileFields(StaffDraft draft) => {
    'SoDienThoai': draft.phone.trim(),
    'SoCMND': draft.idNumber.trim(),
    'DiaChi': draft.address.trim(),
    'NgaySinh': draft.birthDate == null
        ? null
        : '${draft.birthDate!.year.toString().padLeft(4, '0')}-'
              '${draft.birthDate!.month.toString().padLeft(2, '0')}-'
              '${draft.birthDate!.day.toString().padLeft(2, '0')}',
    'AnhHoSo': draft.photoBase64.trim(),
    'AnhHoSoMime': draft.photoMime.trim(),
  };

  Future<int> _activeAdmins({String? exceptId}) async {
    final rows = await _accounts
        .find(
          _aliveFilter({
            'VaiTro': StaffRole.admin.key,
            'DangHoatDong': {r'$ne': false},
          }),
        )
        .toList();
    return rows.where((row) => '${row['_id']}' != exceptId).length;
  }

  String _newToken() {
    final random = Random.secure();
    return base64UrlEncode(List<int>.generate(32, (_) => random.nextInt(256)));
  }

  Future<void> _storeSession(StaffAccount account) async {
    final token = _newToken();
    final salt = PasswordHasher.newSalt();
    await _accounts.updateOne(
      {'_id': account.id},
      {
        r'$set': {
          'PhienSalt': salt,
          'PhienHash': PasswordHasher.hash(token, salt),
        },
      },
    );
    await _sessionStore.save(
      SavedAuthSession(
        accountId: account.id,
        token: token,
        username: account.username,
      ),
    );
  }

  Future<void> _clearStoredSession({String? accountId}) async {
    final saved = await _sessionStore.load();
    final id = accountId ?? saved?.accountId;
    await _sessionStore.clear();
    if (id == null || id.isEmpty) return;
    await _connect();
    await _accounts.updateOne(
      {'_id': id},
      {
        r'$unset': {'PhienSalt': '', 'PhienHash': ''},
      },
    );
  }

  static const _seedId = 'default-accounts-v1';
  static const _lienPermissionsId = 'lien-permissions-all-except-employees-v1';

  @override
  Future<void> seedAccounts() async {
    await _connect();
    final marker = _db.collection('_app_auth_seed');
    if (await marker.findOne({'_id': _seedId}) == null) {
      await _seedAccount(
        username: 'admin',
        fullName: 'Quản trị',
        password: r'XeMay2026@123#',
        role: StaffRole.admin,
        permissions: StaffPermission.values.toSet(),
      );
      await _seedAccount(
        username: 'Lien',
        fullName: 'Lien',
        password: '123123',
        role: StaffRole.staff,
        permissions: StaffPermission.shopWithoutEmployees,
      );
      await marker.updateOne(
        {'_id': _seedId},
        {
          r'$setOnInsert': {'_id': _seedId, 'NgayTao': DateTime.now().toUtc()},
        },
        upsert: true,
      );
    }
    if (await marker.findOne({'_id': _lienPermissionsId}) != null) return;
    await _grantLienShopPermissions();
    await marker.updateOne(
      {'_id': _lienPermissionsId},
      {
        r'$setOnInsert': {
          '_id': _lienPermissionsId,
          'NgayTao': DateTime.now().toUtc(),
        },
      },
      upsert: true,
    );
  }

  Future<void> _grantLienShopPermissions() async {
    final existing = await _findUsername('Lien');
    if (existing == null) return;
    if (StaffRole.fromKey(existing['VaiTro']?.toString()) == StaffRole.admin) {
      return;
    }
    await _accounts.updateOne(
      {'_id': existing['_id']},
      {
        r'$set': {
          'Quyen': [
            for (final permission in StaffPermission.shopWithoutEmployees)
              permission.key,
          ],
          'NgayCapNhat': DateTime.now().toUtc(),
        },
      },
    );
  }

  Future<void> _seedAccount({
    required String username,
    required String fullName,
    required String password,
    required StaffRole role,
    required Set<StaffPermission> permissions,
  }) async {
    final salt = PasswordHasher.newSalt();
    final hash = PasswordHasher.hash(password, salt);
    final existing = await _findUsername(username);
    if (existing == null) {
      await _accounts.insertOne({
        '_id': ObjectId().oid,
        'TenDangNhap': username,
        'HoTen': fullName,
        'VaiTro': role.key,
        'DangHoatDong': true,
        'Quyen': [for (final permission in permissions) permission.key],
        'MatKhauSalt': salt,
        'MatKhauHash': hash,
        'NgayTao': DateTime.now().toUtc(),
      });
      return;
    }
    await _accounts.updateOne(
      {'_id': existing['_id']},
      {
        r'$set': {
          'VaiTro': role.key,
          'DangHoatDong': true,
          'Quyen': [for (final permission in permissions) permission.key],
          'MatKhauSalt': salt,
          'MatKhauHash': hash,
          'PhienSalt': '',
          'PhienHash': '',
          'NgayCapNhat': DateTime.now().toUtc(),
        },
      },
    );
  }

  @override
  Future<bool> hasAccounts() async {
    await _connect();
    return await _accounts.count(_aliveFilter()) > 0;
  }

  @override
  Future<String> rememberedUsername() => _sessionStore.rememberedUsername();

  @override
  Future<StaffAccount?> restoreSession() async {
    final saved = await _sessionStore.load();
    if (saved == null) return null;
    await _connect();
    final row = await _accounts.findOne(_aliveFilter({'_id': saved.accountId}));
    if (row == null ||
        !PasswordHasher.verify(
          saved.token,
          '${row['PhienSalt'] ?? ''}',
          '${row['PhienHash'] ?? ''}',
        )) {
      await _sessionStore.clear();
      return null;
    }
    final account = StaffAccount.fromMap(row);
    if (!account.active) {
      await _sessionStore.clear();
      return null;
    }
    StaffActor.current = account;
    return account;
  }

  @override
  Future<StaffAccount> bootstrapAdmin({
    required String username,
    required String fullName,
    required String password,
  }) async {
    await _connect();
    if (await hasAccounts()) {
      throw const AuthException('Đã có tài khoản. Hãy đăng nhập.');
    }
    _validateCredentials(username, password);
    if (fullName.trim().isEmpty) {
      throw const AuthException('Vui lòng nhập họ tên quản trị.');
    }
    final salt = PasswordHasher.newSalt();
    final id = ObjectId().oid;
    final row = {
      '_id': id,
      'TenDangNhap': username.trim(),
      'HoTen': fullName.trim(),
      'VaiTro': StaffRole.admin.key,
      'DangHoatDong': true,
      'Quyen': [
        for (final permission in StaffPermission.values) permission.key,
      ],
      'MatKhauSalt': salt,
      'MatKhauHash': PasswordHasher.hash(password, salt),
      'NgayTao': DateTime.now().toUtc(),
    };
    final account = StaffAccount.fromMap(row);
    StaffActor.current = account;
    await _accounts.insertOne(row);
    await _storeSession(account);
    await _sessionStore.rememberUsername(account.username);
    return account;
  }

  @override
  Future<StaffAccount> login(
    String username,
    String password, {
    bool remember = true,
  }) async {
    await _connect();
    final row = await _findUsername(username);
    if (row == null ||
        !PasswordHasher.verify(
          password,
          '${row['MatKhauSalt'] ?? ''}',
          '${row['MatKhauHash'] ?? ''}',
        )) {
      throw const AuthException('Tên đăng nhập hoặc mật khẩu không đúng.');
    }
    final account = StaffAccount.fromMap(row);
    if (!account.active) {
      throw const AuthException('Tài khoản đã bị khóa.');
    }
    StaffActor.current = account;
    try {
      await _sessionStore.rememberUsername(account.username);
      if (remember) {
        await _storeSession(account);
      } else {
        await _clearStoredSession(accountId: account.id);
        await _sessionStore.rememberUsername(account.username);
      }
      return account;
    } catch (_) {
      if (StaffActor.current?.id == account.id) StaffActor.current = null;
      rethrow;
    }
  }

  @override
  Future<void> logout() async {
    await _clearStoredSession();
  }

  @override
  Future<List<StaffAccount>> list({String search = ''}) async {
    await _connect();
    final term = search.trim();
    final filter = _aliveFilter(
      term.isEmpty
          ? null
          : {
              r'$or': [
                {
                  'TenDangNhap': {
                    r'$regex': RegExp.escape(term),
                    r'$options': 'i',
                  },
                },
                {
                  'HoTen': {r'$regex': RegExp.escape(term), r'$options': 'i'},
                },
                {
                  'SoDienThoai': {
                    r'$regex': RegExp.escape(term),
                    r'$options': 'i',
                  },
                },
                {
                  'SoCMND': {r'$regex': RegExp.escape(term), r'$options': 'i'},
                },
              ],
            },
    );
    final rows = await _accounts
        .modernFind(filter: filter, sort: {'HoTen': 1, 'TenDangNhap': 1})
        .toList();
    return rows.map(StaffAccount.fromMap).toList();
  }

  @override
  Future<StaffAccount> save(
    StaffDraft draft, {
    required StaffAccount actor,
  }) async {
    await _connect();
    if (!actor.can(StaffPermission.employees)) {
      throw const AuthException('Bạn không có quyền quản lý nhân viên.');
    }
    final username = draft.username.trim();
    final fullName = draft.fullName.trim();
    _validateCredentials(
      username,
      draft.password,
      requirePassword: draft.id == null,
    );
    if (fullName.isEmpty) {
      throw const AuthException('Vui lòng nhập họ tên nhân viên.');
    }
    _validateProfile(draft);
    final duplicate = await _findUsername(username);
    if (duplicate != null && '${duplicate['_id']}' != draft.id) {
      throw const AuthException('Tên đăng nhập đã được dùng.');
    }
    var role = draft.role;
    var permissions = role == StaffRole.admin
        ? StaffPermission.values.toSet()
        : {...draft.permissions};
    if (draft.id == null) {
      if (!actor.canAssignRole(role)) {
        throw const AuthException(
          'Nhân viên không thể tạo tài khoản quản trị.',
        );
      }
      final salt = PasswordHasher.newSalt();
      final row = {
        '_id': ObjectId().oid,
        'TenDangNhap': username,
        'HoTen': fullName,
        'VaiTro': role.key,
        'DangHoatDong': draft.active,
        'Quyen': [for (final permission in permissions) permission.key],
        'MatKhauSalt': salt,
        'MatKhauHash': PasswordHasher.hash(draft.password, salt),
        ..._profileFields(draft),
        'NgayTao': DateTime.now().toUtc(),
      };
      await _accounts.insertOne(row);
      return StaffAccount.fromMap(row);
    }

    final current = await _accounts.findOne(_aliveFilter({'_id': draft.id}));
    if (current == null) {
      throw const AuthException('Nhân viên không còn tồn tại.');
    }
    final existing = StaffAccount.fromMap(current);
    var active = draft.active;
    if (!actor.canEditPermissionsOf(existing)) {
      if (role != existing.role ||
          !_samePermissions(permissions, existing.permissions) ||
          active != existing.active) {
        throw const AuthException(
          'Nhân viên không thể tự sửa quyền hoặc trạng thái của mình, cũng như của quản trị viên.',
        );
      }
      role = existing.role;
      permissions = {...existing.permissions};
      active = existing.active;
    } else if (!actor.canAssignRole(role)) {
      throw const AuthException('Nhân viên không thể cấp quyền quản trị.');
    }
    if (existing.id == actor.id && !active) {
      throw const AuthException('Không thể tự khóa tài khoản đang đăng nhập.');
    }
    if (existing.isAdmin &&
        (!active || role != StaffRole.admin) &&
        await _activeAdmins(exceptId: existing.id) == 0) {
      throw const AuthException('Phải giữ ít nhất một tài khoản quản trị.');
    }
    final update = <String, dynamic>{
      'TenDangNhap': username,
      'HoTen': fullName,
      'VaiTro': role.key,
      'DangHoatDong': active,
      'Quyen': [for (final permission in permissions) permission.key],
      ..._profileFields(draft),
      'NgayCapNhat': DateTime.now().toUtc(),
    };
    if (draft.password.trim().isNotEmpty) {
      if (!actor.canResetPasswordOf(existing)) {
        throw const AuthException(
          'Nhân viên không thể đặt lại mật khẩu của quản trị viên.',
        );
      }
      if (draft.password.length < 6) {
        throw const AuthException('Mật khẩu phải có ít nhất 6 ký tự.');
      }
      final salt = PasswordHasher.newSalt();
      update['MatKhauSalt'] = salt;
      update['MatKhauHash'] = PasswordHasher.hash(draft.password, salt);
      update['PhienSalt'] = '';
      update['PhienHash'] = '';
    }
    if (!active) {
      update['PhienSalt'] = '';
      update['PhienHash'] = '';
    }
    await _accounts.updateOne({'_id': draft.id}, {r'$set': update});
    return StaffAccount.fromMap({...current, ...update, '_id': draft.id});
  }

  bool _samePermissions(
    Set<StaffPermission> left,
    Set<StaffPermission> right,
  ) => left.length == right.length && left.containsAll(right);

  Future<void> _writePassword(String accountId, String newPassword) async {
    if (newPassword.length < 6) {
      throw const AuthException('Mật khẩu phải có ít nhất 6 ký tự.');
    }
    final salt = PasswordHasher.newSalt();
    await _accounts.updateOne(
      {'_id': accountId},
      {
        r'$set': {
          'MatKhauSalt': salt,
          'MatKhauHash': PasswordHasher.hash(newPassword, salt),
          'PhienSalt': '',
          'PhienHash': '',
          'NgayCapNhat': DateTime.now().toUtc(),
        },
      },
    );
  }

  @override
  Future<void> changePassword({
    required StaffAccount account,
    required String currentPassword,
    required String newPassword,
  }) async {
    await _connect();
    final row = await _accounts.findOne(_aliveFilter({'_id': account.id}));
    if (row == null ||
        !PasswordHasher.verify(
          currentPassword,
          '${row['MatKhauSalt'] ?? ''}',
          '${row['MatKhauHash'] ?? ''}',
        )) {
      throw const AuthException('Mật khẩu hiện tại không đúng.');
    }
    await _writePassword(account.id, newPassword);
    final saved = await _sessionStore.load();
    if (saved?.accountId == account.id) {
      await _storeSession(account);
    }
  }

  @override
  Future<void> resetPassword({
    required StaffAccount actor,
    required String accountId,
    required String newPassword,
  }) async {
    await _connect();
    if (!actor.can(StaffPermission.employees)) {
      throw const AuthException('Bạn không có quyền quản lý nhân viên.');
    }
    final row = await _accounts.findOne(_aliveFilter({'_id': accountId}));
    if (row == null) {
      throw const AuthException('Nhân viên không còn tồn tại.');
    }
    if (!actor.canResetPasswordOf(StaffAccount.fromMap(row))) {
      throw const AuthException(
        'Nhân viên không thể đặt lại mật khẩu của quản trị viên.',
      );
    }
    await _writePassword(accountId, newPassword);
    final saved = await _sessionStore.load();
    if (saved?.accountId == accountId) {
      await _sessionStore.clear();
    }
  }

  @override
  Future<void> close() async {
    if (_db.isConnected) await _db.close();
  }
}
