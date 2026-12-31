import 'dart:async';

import 'package:flutter/material.dart';

import '../../controllers/auth_controller.dart';
import '../../models/repositories/auth_repository.dart';
import '../../services/mongo_auth_repository.dart';
import 'login_screen.dart';
import 'session_scope.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.child, this.repositoryFactory});
  final Widget child;
  final AuthRepository Function()? repositoryFactory;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final AuthRepository _repository;
  late final AuthController _controller;
  late final bool _ownsRepository;

  @override
  void initState() {
    super.initState();
    _ownsRepository = widget.repositoryFactory == null;
    _repository = widget.repositoryFactory?.call() ?? MongoAuthRepository();
    _controller = AuthController(_repository);
    unawaited(_controller.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    if (_ownsRepository) unawaited(_repository.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      if (_controller.loading) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (_controller.error != null && _controller.user == null) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_controller.error!, textAlign: TextAlign.center),
                TextButton(
                  onPressed: _controller.load,
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          ),
        );
      }
      if (_controller.needsSetup) {
        return LoginScreen(controller: _controller, setup: true);
      }
      if (_controller.user == null) {
        return LoginScreen(controller: _controller);
      }
      return SessionScope(controller: _controller, child: widget.child);
    },
  );
}
