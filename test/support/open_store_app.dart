import 'package:flutter_test/flutter_test.dart';

Future<void> openStoreApp(
  WidgetTester tester, {
  bool dismissReminder = true,
}) async {
  await tester.pumpAndSettle();
  if (!dismissReminder) return;
  final later = find.text('Để sau');
  if (later.evaluate().isNotEmpty) {
    await tester.tap(later.first);
    await tester.pumpAndSettle();
  }
}
