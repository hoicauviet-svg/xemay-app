/// Permission keys stored on each employee account.
enum StaffPermission {
  sales('sales', 'Bán hàng'),
  goodsReceipt('goodsReceipt', 'Nhập hàng'),
  products('products', 'Sản phẩm'),
  customers('customers', 'Khách hàng'),
  partners('partners', 'Đối tác / nhà cung cấp'),
  pawn('pawn', 'Cầm đồ'),
  finance('finance', 'Tài chính'),
  reports('reports', 'Báo cáo'),
  settings('settings', 'Cài đặt'),
  employees('employees', 'Nhân viên');

  const StaffPermission(this.key, this.label);
  final String key, label;

  static StaffPermission? fromKey(String key) {
    for (final permission in values) {
      if (permission.key == key) return permission;
    }
    return null;
  }

  static Set<StaffPermission> get shopWithoutEmployees => {
    for (final permission in values)
      if (permission != employees) permission,
  };
}

enum StaffRole {
  admin('quan_tri', 'Quản trị'),
  staff('nhan_vien', 'Nhân viên');

  const StaffRole(this.key, this.label);
  final String key, label;

  static StaffRole fromKey(String? key) =>
      key == StaffRole.admin.key ? StaffRole.admin : StaffRole.staff;
}

class StaffAccount {
  const StaffAccount({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    required this.active,
    required this.permissions,
    this.phone = '',
    this.idNumber = '',
    this.address = '',
    this.birthDate,
    this.photoBase64 = '',
    this.photoMime = '',
  });

  factory StaffAccount.fromMap(Map<String, dynamic> row) {
    final role = StaffRole.fromKey(row['VaiTro']?.toString());
    final raw = row['Quyen'];
    final permissions = role == StaffRole.admin
        ? StaffPermission.values.toSet()
        : {
            for (final item in raw is List ? raw : const [])
              if (StaffPermission.fromKey('$item') != null)
                StaffPermission.fromKey('$item')!,
          };
    return StaffAccount(
      id: '${row['_id']}',
      username: '${row['TenDangNhap'] ?? ''}',
      fullName: '${row['HoTen'] ?? ''}',
      role: role,
      active: row['DangHoatDong'] != false && row['DaXoa'] != true,
      permissions: permissions,
      phone: '${row['SoDienThoai'] ?? ''}',
      idNumber: '${row['SoCMND'] ?? ''}',
      address: '${row['DiaChi'] ?? ''}',
      birthDate: _parseDate(row['NgaySinh']),
      photoBase64: '${row['AnhHoSo'] ?? ''}',
      photoMime: '${row['AnhHoSoMime'] ?? ''}',
    );
  }

  final String id, username, fullName;
  final StaffRole role;
  final bool active;
  final Set<StaffPermission> permissions;
  final String phone, idNumber, address, photoBase64, photoMime;
  final DateTime? birthDate;

  bool get isAdmin => role == StaffRole.admin;
  bool get hasPhoto => photoBase64.trim().isNotEmpty;
  bool can(StaffPermission permission) =>
      active && (isAdmin || permissions.contains(permission));

  bool canEditPermissionsOf(StaffAccount target) {
    if (!can(StaffPermission.employees)) return false;
    if (isAdmin) return true;
    return target.id != id && !target.isAdmin;
  }

  bool canAssignRole(StaffRole role) => isAdmin || role != StaffRole.admin;

  bool canResetPasswordOf(StaffAccount target) {
    if (!can(StaffPermission.employees)) return false;
    return isAdmin || !target.isAdmin;
  }

  Map<String, dynamic> toPublicMap() => {
    '_id': id,
    'TenDangNhap': username,
    'HoTen': fullName,
    'VaiTro': role.key,
    'DangHoatDong': active,
    'Quyen': [for (final permission in permissions) permission.key],
    'SoDienThoai': phone,
    'SoCMND': idNumber,
    'DiaChi': address,
    'NgaySinh': birthDate?.toIso8601String(),
    'AnhHoSo': photoBase64,
    'AnhHoSoMime': photoMime,
  };
}

DateTime? _parseDate(dynamic value) {
  if (value is DateTime) return DateTime(value.year, value.month, value.day);
  final parsed = DateTime.tryParse('$value');
  if (parsed == null) return null;
  return DateTime(parsed.year, parsed.month, parsed.day);
}

class StaffDraft {
  StaffDraft({
    this.id,
    this.username = '',
    this.fullName = '',
    this.role = StaffRole.staff,
    this.active = true,
    Set<StaffPermission>? permissions,
    this.password = '',
    this.phone = '',
    this.idNumber = '',
    this.address = '',
    this.birthDate,
    this.photoBase64 = '',
    this.photoMime = '',
  }) : permissions = permissions ?? {StaffPermission.sales};

  factory StaffDraft.fromAccount(StaffAccount account) => StaffDraft(
    id: account.id,
    username: account.username,
    fullName: account.fullName,
    role: account.role,
    active: account.active,
    permissions: {...account.permissions},
    phone: account.phone,
    idNumber: account.idNumber,
    address: account.address,
    birthDate: account.birthDate,
    photoBase64: account.photoBase64,
    photoMime: account.photoMime,
  );

  String? id;
  String username, fullName, password, phone, idNumber, address;
  String photoBase64, photoMime;
  StaffRole role;
  bool active;
  DateTime? birthDate;
  Set<StaffPermission> permissions;
}
