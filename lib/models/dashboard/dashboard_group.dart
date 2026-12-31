import '../auth/staff_account.dart';
import 'dashboard_module.dart';

/// Business groups shared by the sidebar and section tabs.
enum DashboardGroup {
  goodsReceipt('Nhập hàng', [
    DashboardModule.receiptNewVehicles,
    DashboardModule.receiptUsedVehicles,
    DashboardModule.receiptParts,
  ]),
  products('Sản phẩm', [
    DashboardModule.newVehicles,
    DashboardModule.usedVehicles,
    DashboardModule.parts,
    DashboardModule.services,
  ]),
  customers('Khách hàng', [
    DashboardModule.customers,
    DashboardModule.customerMerge,
  ]),
  partners('Đối tác / nhà cung cấp', [
    DashboardModule.partners,
    DashboardModule.carriers,
  ]),
  pawn('Cầm đồ', [DashboardModule.pawnContracts]),
  finance('Tài chính', [
    DashboardModule.cashbook,
    DashboardModule.fundingLoans,
    DashboardModule.openingDebt,
  ]),
  reports('Báo cáo', [DashboardModule.reports]),
  employees('Nhân viên', [DashboardModule.employees]),
  settings('Cài đặt', [DashboardModule.settings]),
  about('Giới thiệu', [DashboardModule.about, DashboardModule.versions]);

  const DashboardGroup(this.label, this.modules);
  final String label;
  final List<DashboardModule> modules;

  StaffPermission? get permission => switch (this) {
    DashboardGroup.goodsReceipt => StaffPermission.goodsReceipt,
    DashboardGroup.products => StaffPermission.products,
    DashboardGroup.customers => StaffPermission.customers,
    DashboardGroup.partners => StaffPermission.partners,
    DashboardGroup.pawn => StaffPermission.pawn,
    DashboardGroup.finance => StaffPermission.finance,
    DashboardGroup.reports => StaffPermission.reports,
    DashboardGroup.employees => StaffPermission.employees,
    DashboardGroup.settings => StaffPermission.settings,
    DashboardGroup.about => null,
  };

  bool allowedFor(StaffAccount? user) {
    if (user == null) return false;
    final required = permission;
    return required == null || user.can(required);
  }
}
