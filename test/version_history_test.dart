import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xemay_app/core/app_version.dart';
import 'package:xemay_app/models/updates/app_release.dart';
import 'package:xemay_app/models/updates/app_version_info.dart';
import 'package:xemay_app/services/github_release_history.dart';
import 'package:xemay_app/views/about/version_history_section.dart';

class _Loader implements ReleaseHistoryLoader {
  _Loader(this.releases, {this.error});
  final List<AppVersionInfo> releases;
  final UpdateException? error;

  @override
  Future<List<AppVersionInfo>> fetch() async {
    if (error != null) throw error!;
    return releases;
  }
}

void main() {
  test('GitHub release JSON becomes version labels and skips drafts', () {
    final releases = HttpReleaseHistoryLoader.parseReleaseHistory(
      jsonEncode([
        {
          'tag_name': 'v1.0.1-build.25',
          'name': 'Xe Máy Toàn Hợp 1.0.1+25',
          'published_at': '2026-12-01T10:24:01Z',
          'body': 'Sửa lỗi tải pdfium.',
          'draft': false,
        },
        {'tag_name': 'v1.0.1-build.24', 'draft': true},
        {'tag_name': 'nhãn-lạ', 'name': 'Bản cũ'},
      ]),
    );
    expect(releases.length, 2);
    expect(releases.first.label, '1.0.1+25');
    expect(releases.first.notes, 'Sửa lỗi tải pdfium.');
    expect(releases.first.publishedAt, isNotNull);
    expect(releases.last.label, 'nhãn-lạ');
  });

  testWidgets('version history lists releases and marks the running build', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final loader = _Loader([
      AppVersionInfo(
        tag: 'v${AppVersion.name}-build.${AppVersion.build}',
        title: 'Bản đang chạy',
        publishedAt: DateTime(2026, 12, 1),
        notes: 'Bản mới nhất.',
      ),
      AppVersionInfo(
        tag: 'v1.0.1-build.24',
        title: 'Bản trước',
        publishedAt: DateTime(2026, 11, 30),
        notes: '',
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: VersionHistorySection(loader: loader),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(AppVersion.label), findsOneWidget);
    expect(find.text('1.0.1+24'), findsOneWidget);
    expect(find.text('Đang dùng'), findsOneWidget);
    expect(find.text('Bản mới nhất.'), findsOneWidget);
    expect(find.text('01/12/2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('version history shows the failure and can retry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final loader = _Loader(
      const [],
      error: const UpdateException('GitHub trả về mã 403.'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: VersionHistorySection(loader: loader),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('GitHub trả về mã 403.'), findsOneWidget);
    expect(find.byKey(const ValueKey('version-history-retry')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
