import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/updates/app_release.dart';
import '../models/updates/app_version_info.dart';

/// Release history of the app repository, newest first.
const githubReleasesApiUrl =
    'https://api.github.com/repos/hoicauviet-svg/xemay-app/releases?per_page=30';

abstract class ReleaseHistoryLoader {
  Future<List<AppVersionInfo>> fetch();
}

class HttpReleaseHistoryLoader implements ReleaseHistoryLoader {
  HttpReleaseHistoryLoader({
    this.client,
    this.url = githubReleasesApiUrl,
  });
  final HttpClient? client;
  final String url;
  static const _limit = 2 * 1024 * 1024;

  @override
  Future<List<AppVersionInfo>> fetch() async {
    final http = client ?? HttpClient();
    final owned = client == null;
    try {
      http.connectionTimeout = const Duration(seconds: 20);
      final request = await http.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'xemay-app');
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      if (response.statusCode != 200) {
        throw UpdateException(
          'GitHub trả về mã ${response.statusCode} khi đọc lịch sử phiên bản.',
        );
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        bytes.addAll(chunk);
        if (bytes.length > _limit) {
          throw const UpdateException('Lịch sử phiên bản quá lớn để đọc.');
        }
      }
      return parseReleaseHistory(utf8.decode(bytes));
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      throw const UpdateException('Hết thời gian chờ GitHub.');
    } catch (_) {
      throw const UpdateException(
        'Chưa tải được lịch sử phiên bản từ GitHub.',
      );
    } finally {
      if (owned) http.close(force: true);
    }
  }

  static List<AppVersionInfo> parseReleaseHistory(String body) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      throw const UpdateException('Dữ liệu phiên bản không đọc được.');
    }
    if (decoded is! List) {
      throw const UpdateException('Dữ liệu phiên bản không đúng định dạng.');
    }
    final releases = <AppVersionInfo>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final info = AppVersionInfo.fromGitHub(Map<String, dynamic>.from(item));
      if (info != null) releases.add(info);
    }
    return releases;
  }
}
