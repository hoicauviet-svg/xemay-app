import 'package:flutter_test/flutter_test.dart';
import 'package:xemay_app/controllers/auth_controller.dart';
import 'package:xemay_app/services/change_history.dart';
import 'package:xemay_app/services/staff_actor.dart';

import 'support/fake_auth_repository.dart';

void main() {
  tearDown(() => StaffActor.current = null);

  test('Signed-in staff become the actor for later writes', () async {
    final auth = AuthController(FakeAuthRepository.signedOut());
    addTearDown(auth.dispose);
    await auth.load();
    expect(StaffActor.current, isNull);

    expect(await auth.login('admin', 'admin123'), isNull);
    expect(StaffActor.current?.username, 'admin');
    expect(StaffActor.displayName, 'Quản trị kiểm thử');

    await auth.logout();
    expect(StaffActor.current, isNull);
  });

  test('Inserts and updates keep the creator and record the editor', () {
    StaffActor.current = FakeAuthRepository.admin;
    final document = <String, dynamic>{'TenKhachHang': 'Minh'};
    StaffActor.stampDocument(document, creating: true);
    expect(document['IdNguoiTao'], 'admin-1');
    expect(document['NguoiTao'], 'Quản trị kiểm thử');
    expect(document['NguoiCapNhat'], 'Quản trị kiểm thử');

    final update = StaffActor.stampUpdate({
      r'$set': {'TenKhachHang': 'Minh Anh'},
    });
    expect(update[r'$set']['TenKhachHang'], 'Minh Anh');
    expect(update[r'$set']['NguoiCapNhat'], 'Quản trị kiểm thử');
    expect(update[r'$set'].containsKey('NguoiTao'), isFalse);
  });

  test('Insert-once retries stay insert-only', () {
    StaffActor.current = FakeAuthRepository.admin;
    final update = StaffActor.stampUpdate({
      r'$setOnInsert': {'_id': 'sale:1', 'IdHoaDon': 7},
    }, upsert: true);
    expect(update.containsKey(r'$set'), isFalse);
    expect(update[r'$setOnInsert']['IdNguoiTao'], 'admin-1');
    expect(update[r'$setOnInsert']['NguoiCapNhat'], 'Quản trị kiểm thử');
  });

  test('Session writes and automatic repairs stay unstamped', () async {
    StaffActor.current = FakeAuthRepository.admin;
    final session = {
      r'$set': {'PhienSalt': 'salt', 'PhienHash': 'hash'},
    };
    expect(StaffActor.stampUpdate(session), same(session));

    await StaffActor.withoutRecording(() async {
      final document = <String, dynamic>{'DiaChiChiTiet': 'Huế'};
      StaffActor.stampDocument(document, creating: false);
      expect(document.containsKey('NguoiCapNhat'), isFalse);
    });
    expect(StaffActor.active, isTrue);
  });

  test('Change history stores the person who made the change', () {
    StaffActor.current = FakeAuthRepository.admin;
    final entry = ChangeHistory.entry(
      action: 'edit',
      kind: 'customer',
      parentId: 3,
      source: 'customer',
      requestId: 'req-1',
      summary: 'Sửa khách hàng #3',
    );
    expect(entry['IdNguoiThucHien'], 'admin-1');
    expect(entry['NguoiThucHien'], 'Quản trị kiểm thử');
    expect(entry['TenDangNhapThucHien'], 'admin');
  });
}
