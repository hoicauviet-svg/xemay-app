import 'package:flutter/material.dart';

import '../../controllers/app_update_controller.dart';
import '../../services/github_release_history.dart';
import '../settings/app_update_panel.dart';
import 'version_history_section.dart';

/// Update controls plus the released-version list from GitHub.
class VersionsTab extends StatelessWidget {
  const VersionsTab({super.key, this.updateController, this.historyLoader});
  final AppUpdateController? updateController;
  final ReleaseHistoryLoader? historyLoader;

  @override
  Widget build(BuildContext context) => AppUpdatePanel(
    controller: updateController,
    title: 'Phiên bản & cập nhật',
    footer: VersionHistorySection(loader: historyLoader),
  );
}
