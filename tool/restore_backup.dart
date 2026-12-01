import 'dart:io';

import 'package:xemay_app/models/settings/database_settings.dart';
import 'package:xemay_app/services/mongo_data_backup.dart';

/// Restores an app backup zip into a MongoDB database.
///
/// Usage: dart run tool/restore_backup.dart <mongoUri> <backupZip>
Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln('Usage: dart run tool/restore_backup.dart <mongoUri> <backupZip>');
    exit(64);
  }
  final uri = args[0];
  final path = args[1];
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('Không tìm thấy file sao lưu: $path');
    exit(66);
  }
  stdout.writeln('Đang khôi phục $path -> $uri');
  try {
    final result = await MongoDataBackup.importFromFile(
      mongoUri: uri,
      path: path,
      progress: (message) => stdout.writeln('  $message'),
    );
    stdout.writeln(
      'HOÀN TẤT: database=${result.database} '
      'collections=${result.collections} rows=${result.rows}',
    );
  } on DatabaseSettingsException catch (error) {
    stderr.writeln('THẤT BẠI: ${error.message}');
    exit(1);
  }
}
