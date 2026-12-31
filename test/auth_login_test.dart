import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xemay_app/app.dart';
import 'package:xemay_app/models/auth/staff_account.dart';
import 'package:xemay_app/models/repositories/auth_repository.dart';
import 'package:xemay_app/services/auth_session_store.dart';
import 'package:xemay_app/services/password_hasher.dart';

import 'support/fake_auth_repository.dart';
import 'support/fake_database_settings_repository.dart';
import 'support/fake_inventory_repository.dart';
import 'support/fake_sales_repository.dart';
import 'support/fake_service_repository.dart';
import 'support/open_store_app.dart';

void main() {
  test('Password hashes verify and reject a different password', () {
    final salt = PasswordHasher.newSalt();
    final hash = PasswordHasher.hash('secret1', salt);
    expect(PasswordHasher.verify('secret1', salt, hash), isTrue);
    expect(PasswordHasher.verify('secret2', salt, hash), isFalse);
    expect(PasswordHasher.verify('Secret1', salt, hash), isFalse);
    expect(hash.contains('secret1'), isFalse);
  });

  test('Shop staff permissions include every module except employees', () {
    expect(StaffPermission.shopWithoutEmployees, {
      for (final permission in StaffPermission.values)
        if (permission != StaffPermission.employees) permission,
    });
    expect(
      StaffPermission.shopWithoutEmployees.contains(StaffPermission.employees),
      isFalse,
    );
  });

  test('Login matches the username exactly, including letter case', () async {
    final auth = FakeAuthRepository.signedOut();
    expect(
      () => auth.login('Admin', 'admin123'),
      throwsA(isA<AuthException>()),
    );
    final account = await auth.login('admin', 'admin123');
    expect(account.username, 'admin');
  });

  testWidgets('First launch asks to create the admin account', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = FakeAuthRepository.empty();
    await tester.pumpWidget(
      StoreApp(
        authRepositoryFactory: () => auth,
        databaseSettingsRepositoryFactory: FakeDatabaseSettingsRepository.new,
        salesRepositoryFactory: FakeSalesRepository.new,
        inventoryRepositoryFactory: FakeInventoryRepository.new,
        serviceRepositoryFactory: FakeServiceRepository.new,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tạo tài khoản quản trị'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('setup-full-name')),
      'Chủ cửa hàng',
    );
    await tester.enterText(find.byKey(const ValueKey('login-username')), 'chu');
    await tester.enterText(
      find.byKey(const ValueKey('login-password')),
      'matkhau',
    );
    await tester.enterText(
      find.byKey(const ValueKey('setup-confirm-password')),
      'matkhau',
    );
    await tester.tap(find.text('Tạo tài khoản'));
    await openStoreApp(tester);
    expect(find.text('Bán hàng'), findsWidgets);
    expect(find.text('Nhân viên'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Login rejects a wrong password and opens the shop after success',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = FakeAuthRepository.signedOut();
      await tester.pumpWidget(
        StoreApp(
          authRepositoryFactory: () => auth,
          databaseSettingsRepositoryFactory: FakeDatabaseSettingsRepository.new,
          salesRepositoryFactory: FakeSalesRepository.new,
          inventoryRepositoryFactory: FakeInventoryRepository.new,
          serviceRepositoryFactory: FakeServiceRepository.new,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Đăng nhập'), findsWidgets);
      await tester.enterText(
        find.byKey(const ValueKey('login-username')),
        'admin',
      );
      await tester.enterText(
        find.byKey(const ValueKey('login-password')),
        'sai',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
      await tester.pumpAndSettle();
      expect(
        find.text('Tên đăng nhập hoặc mật khẩu không đúng.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('login-password')),
        'admin123',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
      await openStoreApp(tester);
      expect(find.byTooltip('Mở bán hàng'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('nav-employees')));
      await tester.tap(find.byKey(const ValueKey('nav-employees')));
      await tester.pumpAndSettle();
      expect(find.text('Quản trị kiểm thử'), findsWidgets);
      await tester.tap(find.byTooltip('Thêm nhân viên'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('staff-full-name')),
        'Nhân viên bán hàng',
      );
      await tester.enterText(
        find.byKey(const ValueKey('staff-phone')),
        '0901234567',
      );
      await tester.enterText(
        find.byKey(const ValueKey('staff-id-number')),
        '001234567890',
      );
      await tester.enterText(
        find.byKey(const ValueKey('staff-address')),
        'Thôn 1, Xã kiểm thử',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('staff-username')));
      await tester.enterText(
        find.byKey(const ValueKey('staff-username')),
        'banhang',
      );
      await tester.enterText(
        find.byKey(const ValueKey('staff-password')),
        'banhang1',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Nhân viên bán hàng'), findsOneWidget);
      expect(find.text('0901234567'), findsOneWidget);
      expect(auth.accounts.last.phone, '0901234567');
      expect(auth.accounts.last.idNumber, '001234567890');
      expect(auth.accounts.last.address, 'Thôn 1, Xã kiểm thử');
      await tester.tap(find.byTooltip('Đặt lại mật khẩu').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('staff-reset-password')),
        'banhang2',
      );
      await tester.enterText(
        find.byKey(const ValueKey('staff-reset-confirm')),
        'banhang2',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
      await tester.pumpAndSettle();
      expect(auth.passwords['banhang'], 'banhang2');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Đăng xuất'));
      await tester.tap(find.text('Đăng xuất'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Đăng nhập'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Remembered login opens the shop on the next launch', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = MemoryAuthSessionStore();
    final remembered = FakeAuthRepository(signedIn: false, sessionStore: store);
    await tester.pumpWidget(
      StoreApp(
        authRepositoryFactory: () => remembered,
        databaseSettingsRepositoryFactory: FakeDatabaseSettingsRepository.new,
        salesRepositoryFactory: FakeSalesRepository.new,
        inventoryRepositoryFactory: FakeInventoryRepository.new,
        serviceRepositoryFactory: FakeServiceRepository.new,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('login-remember')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('login-username')),
      'admin',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password')),
      'admin123',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await openStoreApp(tester);
    expect(find.byTooltip('Mở bán hàng'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      StoreApp(
        authRepositoryFactory: () =>
            FakeAuthRepository(signedIn: false, sessionStore: store),
        databaseSettingsRepositoryFactory: FakeDatabaseSettingsRepository.new,
        salesRepositoryFactory: FakeSalesRepository.new,
        inventoryRepositoryFactory: FakeInventoryRepository.new,
        serviceRepositoryFactory: FakeServiceRepository.new,
      ),
    );
    await openStoreApp(tester);
    expect(find.byTooltip('Mở bán hàng'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Đăng nhập'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('New staff errors appear as a toast', (tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = FakeAuthRepository();
    await tester.pumpWidget(
      StoreApp(
        authRepositoryFactory: () => auth,
        databaseSettingsRepositoryFactory: FakeDatabaseSettingsRepository.new,
        salesRepositoryFactory: FakeSalesRepository.new,
        inventoryRepositoryFactory: FakeInventoryRepository.new,
        serviceRepositoryFactory: FakeServiceRepository.new,
      ),
    );
    await openStoreApp(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('nav-employees')));
    await tester.tap(find.byKey(const ValueKey('nav-employees')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Thêm nhân viên'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Vui lòng nhập họ tên nhân viên.'), findsOneWidget);
    expect(find.text('Thêm nhân viên'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Staff cannot edit their own permissions or an admin account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const manager = StaffAccount(
      id: 'staff-manager',
      username: 'quanly',
      fullName: 'Nhân viên quản lý',
      role: StaffRole.staff,
      active: true,
      permissions: {StaffPermission.sales, StaffPermission.employees},
    );
    final auth = FakeAuthRepository(
      signedIn: true,
      accounts: [manager, FakeAuthRepository.admin],
      passwords: {'quanly': 'quanly1', 'admin': 'admin123'},
    );
    await tester.pumpWidget(
      StoreApp(
        authRepositoryFactory: () => auth,
        databaseSettingsRepositoryFactory: FakeDatabaseSettingsRepository.new,
        salesRepositoryFactory: FakeSalesRepository.new,
        inventoryRepositoryFactory: FakeInventoryRepository.new,
        serviceRepositoryFactory: FakeServiceRepository.new,
      ),
    );
    await openStoreApp(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('nav-employees')));
    await tester.tap(find.byKey(const ValueKey('nav-employees')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cập nhật nhân viên').first);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Bạn không thể tự sửa quyền hoặc trạng thái của mình, cũng như của quản trị viên.',
      ),
      findsOneWidget,
    );
    final ownSales = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Bán hàng'),
    );
    expect(ownSales.onChanged, isNull);
    final ownActive = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Đang làm việc'),
    );
    expect(ownActive.onChanged, isNull);
    expect(
      tester
          .widget<TextButton>(
            find.byKey(const ValueKey('staff-select-all-permissions')),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Thêm nhân viên'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('staff-select-all-permissions')),
    );
    await tester.tap(
      find.byKey(const ValueKey('staff-select-all-permissions')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Báo cáo'),
          )
          .value,
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('staff-clear-all-permissions')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Bán hàng'),
          )
          .value,
      isFalse,
    );
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cập nhật nhân viên').last);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Bạn không thể tự sửa quyền hoặc trạng thái của mình, cũng như của quản trị viên.',
      ),
      findsOneWidget,
    );
    final adminRole = tester.widget<DropdownButtonFormField<StaffRole>>(
      find.byKey(const ValueKey('staff-role')),
    );
    expect(adminRole.onChanged, isNull);
    expect(find.byKey(const ValueKey('staff-password')), findsNothing);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Đặt lại mật khẩu'), findsOneWidget);
    expect(
      () => auth.resetPassword(
        actor: manager,
        accountId: FakeAuthRepository.admin.id,
        newPassword: 'admin456',
      ),
      throwsA(isA<AuthException>()),
    );
    expect(auth.passwords['admin'], 'admin123');
    expect(
      () => auth.save(
        StaffDraft(
          id: manager.id,
          username: manager.username,
          fullName: manager.fullName,
          role: StaffRole.staff,
          permissions: {
            StaffPermission.sales,
            StaffPermission.employees,
            StaffPermission.products,
          },
        ),
        actor: manager,
      ),
      throwsA(isA<AuthException>()),
    );
    expect(
      () => auth.save(
        StaffDraft(
          id: manager.id,
          username: manager.username,
          fullName: manager.fullName,
          role: StaffRole.staff,
          active: false,
          permissions: manager.permissions,
        ),
        actor: manager,
      ),
      throwsA(isA<AuthException>()),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Staff without a permission cannot open that group', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const staff = StaffAccount(
      id: 'staff-2',
      username: 'banhang',
      fullName: 'Thu ngân',
      role: StaffRole.staff,
      active: true,
      permissions: {StaffPermission.sales},
    );
    final auth = FakeAuthRepository(
      signedIn: true,
      accounts: [staff],
      passwords: {'banhang': 'banhang1'},
    );
    await tester.pumpWidget(
      StoreApp(
        authRepositoryFactory: () => auth,
        databaseSettingsRepositoryFactory: FakeDatabaseSettingsRepository.new,
        salesRepositoryFactory: FakeSalesRepository.new,
        inventoryRepositoryFactory: FakeInventoryRepository.new,
        serviceRepositoryFactory: FakeServiceRepository.new,
      ),
    );
    await openStoreApp(tester);
    expect(find.byTooltip('Mở bán hàng'), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-products')), findsNothing);
    expect(find.byKey(const ValueKey('nav-settings')), findsNothing);
    expect(find.byKey(const ValueKey('nav-employees')), findsNothing);
    expect(find.byKey(const ValueKey('nav-about')), findsOneWidget);
    expect(find.text('Thu ngân'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
