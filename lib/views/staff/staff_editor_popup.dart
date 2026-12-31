import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/auth/staff_account.dart';
import 'staff_avatar.dart';

class StaffEditorPopup extends StatefulWidget {
  const StaffEditorPopup({
    super.key,
    required this.draft,
    required this.actor,
    required this.onSave,
  });
  final StaffDraft draft;
  final StaffAccount actor;
  final Future<String?> Function(StaffDraft draft) onSave;

  @override
  State<StaffEditorPopup> createState() => _StaffEditorPopupState();
}

class _StaffEditorPopupState extends State<StaffEditorPopup> {
  late final StaffDraft _draft = widget.draft;
  final _username = TextEditingController();
  final _fullName = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  final _idNumber = TextEditingController();
  final _address = TextEditingController();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  bool _saving = false;

  bool get _canChangePassword {
    final id = _draft.id;
    if (id == null) return true;
    return widget.actor.canResetPasswordOf(
      StaffAccount(
        id: id,
        username: _draft.username,
        fullName: _draft.fullName,
        role: _draft.role,
        active: _draft.active,
        permissions: _draft.permissions,
      ),
    );
  }

  bool get _permissionsLocked {
    final id = _draft.id;
    if (id == null) return false;
    return !widget.actor.canEditPermissionsOf(
      StaffAccount(
        id: id,
        username: _draft.username,
        fullName: _draft.fullName,
        role: _draft.role,
        active: _draft.active,
        permissions: _draft.permissions,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _username.text = _draft.username;
    _fullName.text = _draft.fullName;
    _phone.text = _draft.phone;
    _idNumber.text = _draft.idNumber;
    _address.text = _draft.address;
  }

  @override
  void dispose() {
    _username.dispose();
    _fullName.dispose();
    _password.dispose();
    _phone.dispose();
    _idNumber.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Ảnh', extensions: ['jpg', 'jpeg', 'png', 'webp']),
      ],
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 1500000) {
      _showError('Ảnh hồ sơ cần nhỏ hơn 1,5 MB.');
      return;
    }
    final name = file.name.toLowerCase();
    final mime = name.endsWith('.png')
        ? 'image/png'
        : name.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';
    setState(() {
      _draft.photoBase64 = base64Encode(bytes);
      _draft.photoMime = mime;
    });
  }

  void _showError(String message) {
    _messenger.currentState
      ?..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _draft.birthDate ?? DateTime(now.year - 25),
      firstDate: DateTime(1940),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (selected == null) return;
    setState(() => _draft.birthDate = selected);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _draft.username = _username.text;
      _draft.fullName = _fullName.text;
      _draft.password = _password.text;
      _draft.phone = _phone.text;
      _draft.idNumber = _idNumber.text;
      _draft.address = _address.text;
    });
    final error = await widget.onSave(_draft);
    if (!mounted) return;
    if (error != null) {
      setState(() => _saving = false);
      _showError(error);
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => ScaffoldMessenger(
    key: _messenger,
    child: Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(child: _dialog()),
    ),
  );

  Widget _dialog() => AlertDialog(
    title: Text(_draft.id == null ? 'Thêm nhân viên' : 'Cập nhật nhân viên'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                StaffAvatar(
                  account: StaffAccount(
                    id: _draft.id ?? '',
                    username: _draft.username,
                    fullName: _fullName.text.isEmpty
                        ? _draft.fullName
                        : _fullName.text,
                    role: _draft.role,
                    active: _draft.active,
                    permissions: _draft.permissions,
                    photoBase64: _draft.photoBase64,
                    photoMime: _draft.photoMime,
                  ),
                  radius: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        key: const ValueKey('staff-photo'),
                        onPressed: _saving ? null : _pickPhoto,
                        child: const Text('Chọn ảnh hồ sơ'),
                      ),
                      if (_draft.photoBase64.isNotEmpty)
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => setState(() {
                                  _draft.photoBase64 = '';
                                  _draft.photoMime = '';
                                }),
                          child: const Text('Xóa ảnh'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('staff-full-name'),
              controller: _fullName,
              decoration: const InputDecoration(labelText: 'Họ tên'),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('staff-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Số điện thoại'),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('staff-id-number'),
              controller: _idNumber,
              decoration: const InputDecoration(labelText: 'Số CMND'),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('staff-address'),
              controller: _address,
              decoration: const InputDecoration(labelText: 'Địa chỉ'),
            ),
            const SizedBox(height: 16),
            InkWell(
              key: const ValueKey('staff-birth-date'),
              onTap: _saving ? null : _pickBirthDate,
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Ngày sinh'),
                child: Text(
                  _draft.birthDate == null
                      ? 'Chọn ngày'
                      : DateFormat('dd/MM/yyyy').format(_draft.birthDate!),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('staff-username'),
              controller: _username,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              decoration: const InputDecoration(labelText: 'Tên đăng nhập'),
            ),
            const SizedBox(height: 16),
            if (_canChangePassword)
              TextField(
                key: const ValueKey('staff-password'),
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: _draft.id == null
                      ? 'Mật khẩu'
                      : 'Mật khẩu mới (để trống nếu giữ nguyên)',
                ),
              ),
            const SizedBox(height: 16),
            DropdownButtonFormField<StaffRole>(
              key: const ValueKey('staff-role'),
              initialValue: _draft.role,
              decoration: const InputDecoration(labelText: 'Vai trò'),
              items: [
                for (final role in StaffRole.values)
                  if (widget.actor.canAssignRole(role) || role == _draft.role)
                    DropdownMenuItem(value: role, child: Text(role.label)),
              ],
              onChanged: _saving || _permissionsLocked
                  ? null
                  : (role) {
                      if (role == null || !widget.actor.canAssignRole(role)) {
                        return;
                      }
                      setState(() {
                        _draft.role = role;
                        if (role == StaffRole.admin) {
                          _draft.permissions = StaffPermission.values.toSet();
                        }
                      });
                    },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Đang làm việc'),
              value: _draft.active,
              onChanged: _saving || _permissionsLocked
                  ? null
                  : (value) => setState(() => _draft.active = value),
            ),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Phân quyền',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  key: const ValueKey('staff-select-all-permissions'),
                  onPressed:
                      _saving ||
                          _permissionsLocked ||
                          _draft.role == StaffRole.admin
                      ? null
                      : () => setState(() {
                          _draft.permissions = StaffPermission.values.toSet();
                        }),
                  child: const Text('Chọn tất cả'),
                ),
                TextButton(
                  key: const ValueKey('staff-clear-all-permissions'),
                  onPressed:
                      _saving ||
                          _permissionsLocked ||
                          _draft.role == StaffRole.admin
                      ? null
                      : () => setState(() => _draft.permissions.clear()),
                  child: const Text('Bỏ chọn tất cả'),
                ),
              ],
            ),
            if (_permissionsLocked)
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(
                    'Bạn không thể tự sửa quyền hoặc trạng thái của mình, cũng như của quản trị viên.',
                    style: TextStyle(color: Color(0xFF6E7D83)),
                  ),
                ),
              ),
            for (final permission in StaffPermission.values)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(permission.label),
                value:
                    _draft.role == StaffRole.admin ||
                    _draft.permissions.contains(permission),
                onChanged:
                    _saving ||
                        _permissionsLocked ||
                        _draft.role == StaffRole.admin
                    ? null
                    : (value) => setState(() {
                        if (value == true) {
                          _draft.permissions.add(permission);
                        } else {
                          _draft.permissions.remove(permission);
                        }
                      }),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Đang lưu…' : 'Lưu'),
      ),
    ],
  );
}
