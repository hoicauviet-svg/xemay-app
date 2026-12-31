import 'dart:async';

import 'package:flutter/material.dart';

import '../../controllers/staff_controller.dart';
import '../../models/auth/staff_account.dart';
import '../../models/repositories/auth_repository.dart';
import '../../services/mongo_auth_repository.dart';
import '../auth/session_scope.dart';
import '../widgets/scrollable_data_table.dart';
import 'staff_avatar.dart';
import 'staff_editor_popup.dart';
import 'staff_reset_password_dialog.dart';

class StaffTab extends StatefulWidget {
  const StaffTab({super.key, this.repository});
  final AuthRepository? repository;

  @override
  State<StaffTab> createState() => _StaffTabState();
}

class _StaffTabState extends State<StaffTab> {
  late final AuthRepository _repository;
  late final bool _ownsRepository;
  StaffController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final sessionRepository = SessionScope.repositoryOf(context);
    _ownsRepository = widget.repository == null && sessionRepository == null;
    _repository =
        widget.repository ?? sessionRepository ?? MongoAuthRepository();
    final actor = SessionScope.userOf(context);
    _controller = StaffController(
      _repository,
      actor ??
          const StaffAccount(
            id: '',
            username: '',
            fullName: '',
            role: StaffRole.staff,
            active: false,
            permissions: {},
          ),
    );
    unawaited(_controller!.load());
  }

  @override
  void dispose() {
    _controller?.dispose();
    if (_ownsRepository) unawaited(_repository.close());
    super.dispose();
  }

  Future<void> _edit([StaffAccount? account]) async {
    final controller = _controller;
    if (controller == null) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => StaffEditorPopup(
        draft: account == null ? StaffDraft() : StaffDraft.fromAccount(account),
        actor: controller.actor,
        onSave: controller.save,
      ),
    );
    if (saved == true && mounted) {
      await SessionScope.maybeOf(context)?.refreshUser();
    }
  }

  Future<void> _resetPassword(StaffAccount account) async {
    final controller = _controller;
    if (controller == null) return;
    final saved = await showStaffResetPasswordDialog(
      context,
      account: account,
      onSave: (password) => controller.resetPassword(account.id, password),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã đặt lại mật khẩu cho ${account.fullName}.')),
      );
      final session = SessionScope.maybeOf(context);
      if (session?.user?.id == account.id) {
        await session?.logout();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5EAED)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: TextField(
                      onChanged: controller.searchChanged,
                      decoration: const InputDecoration(
                        hintText: 'Tìm tên, tài khoản, điện thoại hoặc CMND…',
                        prefixIcon: Icon(Icons.search),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton.filled(
                  tooltip: 'Thêm nhân viên',
                  onPressed: () => _edit(),
                  icon: const Icon(Icons.add),
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(48),
                    minimumSize: const Size.square(48),
                    maximumSize: const Size.square(48),
                    visualDensity: VisualDensity.standard,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(child: _body(controller)),
          ],
        ),
      ),
    );
  }

  Widget _body(StaffController controller) {
    if (controller.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (controller.error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(controller.error!),
            TextButton(
              onPressed: controller.load,
              child: const Text('Thử lại'),
            ),
          ],
        ),
      );
    }
    if (controller.rows.isEmpty) {
      return const Center(child: Text('Chưa có nhân viên phù hợp.'));
    }
    return ScrollableDataTable(
      fixedHeader: true,
      fitWidth: true,
      columnWidths: const [240, 140, 130, 120, 110, 220, 112],
      columns: const [
        DataColumn(label: Text('HỌ TÊN')),
        DataColumn(label: Text('TÀI KHOẢN')),
        DataColumn(label: Text('ĐIỆN THOẠI')),
        DataColumn(label: Text('VAI TRÒ')),
        DataColumn(label: Text('TRẠNG THÁI')),
        DataColumn(label: Text('QUYỀN')),
        DataColumn(label: Text('')),
      ],
      rows: [
        for (final row in controller.rows)
          DataRow(
            cells: [
              DataCell(
                Row(
                  children: [
                    StaffAvatar(account: row),
                    const SizedBox(width: 8),
                    Expanded(child: Text(row.fullName)),
                  ],
                ),
              ),
              DataCell(Text(row.username)),
              DataCell(Text(row.phone.isEmpty ? '—' : row.phone)),
              DataCell(Text(row.role.label)),
              DataCell(Text(row.active ? 'Đang làm việc' : 'Đã khóa')),
              DataCell(
                Text(
                  row.isAdmin
                      ? 'Toàn quyền'
                      : row.permissions.map((p) => p.label).join(', '),
                ),
              ),
              DataCell(
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Cập nhật nhân viên',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 36,
                        height: 36,
                      ),
                      onPressed: () => _edit(row),
                      icon: const Icon(Icons.edit_outlined, size: 20),
                    ),
                    if (_controller!.actor.canResetPasswordOf(row))
                      IconButton(
                        tooltip: 'Đặt lại mật khẩu',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 36,
                        ),
                        onPressed: () => _resetPassword(row),
                        icon: const Icon(Icons.lock_reset, size: 20),
                      ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}
