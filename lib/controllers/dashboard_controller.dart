import 'package:flutter/foundation.dart';
import '../models/auth/staff_account.dart';
import '../models/dashboard/dashboard_group.dart';
import '../models/dashboard/dashboard_module.dart';

class DashboardController extends ChangeNotifier {
  DashboardController({this.user});
  StaffAccount? user;
  DashboardGroup? _group;
  bool _salesActive = true;
  bool get salesActive => _salesActive;
  bool get canSell => user == null || user!.can(StaffPermission.sales);

  void applyUser(StaffAccount? account) {
    final same =
        user?.id == account?.id &&
        user?.role == account?.role &&
        user?.active == account?.active &&
        user?.permissions.length == account?.permissions.length &&
        (user == null ||
            account == null ||
            user!.permissions.containsAll(account.permissions));
    if (same) return;
    user = account;
    if (!canSell && _salesActive) {
      _salesActive = false;
      _group = _firstAllowedGroup();
    }
    if (_group != null && user != null && !_group!.allowedFor(user)) {
      _group = _firstAllowedGroup();
      _salesActive = canSell && _group == null;
    }
    notifyListeners();
  }

  DashboardGroup? _firstAllowedGroup() {
    for (final group in DashboardGroup.values) {
      if (group.allowedFor(user)) return group;
    }
    return null;
  }

  void openSales() {
    if (!canSell) return;
    if (_salesActive) return;
    _salesActive = true;
    notifyListeners();
  }

  final Map<DashboardGroup, int> _selectedTabs = {};

  DashboardGroup? get group => _group;
  int get tabIndex => _group == null ? 0 : _selectedTabs[_group] ?? 0;
  DashboardModule? get module => _group?.modules[tabIndex];

  void selectGroup(DashboardGroup? group) {
    if (group == null) {
      openSales();
      return;
    }
    if (!group.allowedFor(user) && user != null) return;
    if (_group == group && !_salesActive) return;
    _salesActive = false;
    _group = group;
    notifyListeners();
  }

  void openModule(DashboardModule module) {
    final group = DashboardGroup.values.firstWhere(
      (g) => g.modules.contains(module),
    );
    if (!group.allowedFor(user) && user != null) return;
    _salesActive = false;
    _group = group;
    _selectedTabs[group] = group.modules.indexOf(module);
    notifyListeners();
  }

  void selectTab(int index) {
    final group = _group;
    if (group == null || index < 0 || index >= group.modules.length) return;
    if (tabIndex == index) return;
    _selectedTabs[group] = index;
    notifyListeners();
  }
}
