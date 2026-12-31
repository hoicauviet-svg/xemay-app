import 'package:flutter/material.dart';

import '../../controllers/auth_controller.dart';
import '../../models/auth/staff_account.dart';
import '../../models/repositories/auth_repository.dart';

class SessionScope extends InheritedNotifier<AuthController> {
  const SessionScope({
    super.key,
    required AuthController controller,
    required super.child,
  }) : super(notifier: controller);

  static AuthController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SessionScope>()?.notifier;

  static AuthController of(BuildContext context) {
    final controller = maybeOf(context);
    if (controller == null) {
      throw StateError('Chưa có phiên đăng nhập.');
    }
    return controller;
  }

  static StaffAccount? userOf(BuildContext context) => maybeOf(context)?.user;

  static AuthRepository? repositoryOf(BuildContext context) =>
      maybeOf(context)?.repository;
}
