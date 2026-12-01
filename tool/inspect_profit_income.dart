import 'dart:io';

import 'package:xemay_app/models/reports/report_models.dart';
import 'package:xemay_app/services/mongo_reports_repository.dart';

/// Read-only: prints the cash report totals and the profit-block income for a
/// period, using the same calculator the app uses.
///
/// Usage: dart tool/inspect_profit_income.dart <from yyyy-MM-dd> <to yyyy-MM-dd> [mongoUri]
Future<void> main(List<String> args) async {
  final from = args.isNotEmpty ? DateTime.parse(args[0]) : DateTime(2026, 11, 1);
  final to = args.length > 1 ? DateTime.parse(args[1]) : DateTime(2026, 11, 30);
  final repo = MongoReportsRepository(uri: args.length > 2 ? args[2] : null);
  try {
    final data = await repo.load(ReportRange(from: from, to: to));
    final cash = data.sections[ReportKind.cash]!;
    stdout.writeln('Kỳ: ${from.toString().substring(0, 10)} -> ${to.toString().substring(0, 10)}');
    stdout.writeln('');
    stdout.writeln('--- BÁO CÁO THU CHI ---');
    stdout.writeln('Số phiếu : ${cash.rows.length}');
    stdout.writeln('Tổng Thu : ${cash.totals['Thu']}');
    stdout.writeln('Tổng Chi : ${cash.totals['Chi']}');
    stdout.writeln('');
    stdout.writeln('--- BLOCK LỢI NHUẬN ---');
    data.cashflow.income.forEach((key, value) {
      stdout.writeln('Thu  $key = $value');
    });
    data.cashflow.expense.forEach((key, value) {
      stdout.writeln('Chi  $key = $value');
    });
  } finally {
    await repo.close();
  }
}
