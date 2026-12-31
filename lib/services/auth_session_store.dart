import 'dart:convert';
import 'dart:io';

class SavedAuthSession {
  const SavedAuthSession({
    required this.accountId,
    required this.token,
    this.username = '',
  });

  final String accountId, token, username;

  Map<String, dynamic> toJson() => {
    'accountId': accountId,
    'token': token,
    'username': username,
  };

  factory SavedAuthSession.fromJson(Map<String, dynamic> json) =>
      SavedAuthSession(
        accountId: '${json['accountId'] ?? ''}',
        token: '${json['token'] ?? ''}',
        username: '${json['username'] ?? ''}',
      );
}

abstract class AuthSessionStore {
  Future<SavedAuthSession?> load();
  Future<void> save(SavedAuthSession session);
  Future<void> clear();
  Future<String> rememberedUsername();
  Future<void> rememberUsername(String username);
}

class MemoryAuthSessionStore implements AuthSessionStore {
  SavedAuthSession? session;
  String username = '';

  @override
  Future<SavedAuthSession?> load() async => session;

  @override
  Future<void> save(SavedAuthSession value) async {
    session = value;
    username = value.username;
  }

  @override
  Future<void> clear() async {
    session = null;
  }

  @override
  Future<String> rememberedUsername() async => username;

  @override
  Future<void> rememberUsername(String value) async {
    username = value.trim();
  }
}

class FileAuthSessionStore implements AuthSessionStore {
  FileAuthSessionStore({this._directoryOverride});
  final Directory? _directoryOverride;

  Directory get _directory {
    final override = _directoryOverride;
    if (override != null) return override;
    if (Platform.isWindows) {
      final base = Platform.environment['APPDATA'] ?? Directory.systemTemp.path;
      return Directory('$base\\vn.cuahang.xemayApp');
    }
    final home = Platform.environment['HOME'] ?? Directory.systemTemp.path;
    if (Platform.isMacOS) {
      return Directory('$home/Library/Application Support/vn.cuahang.xemayApp');
    }
    return Directory('$home/.local/share/vn.cuahang.xemayApp');
  }

  File get _file =>
      File('${_directory.path}${Platform.pathSeparator}auth-session.json');

  Future<Map<String, dynamic>> _read() async {
    try {
      if (!await _file.exists()) return {};
      final decoded = jsonDecode(await _file.readAsString());
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return {};
  }

  Future<void> _write(Map<String, dynamic> json) async {
    await _directory.create(recursive: true);
    await _file.writeAsString(jsonEncode(json));
  }

  @override
  Future<SavedAuthSession?> load() async {
    final json = await _read();
    final session = SavedAuthSession.fromJson(json);
    if (session.accountId.isEmpty || session.token.isEmpty) return null;
    return session;
  }

  @override
  Future<void> save(SavedAuthSession session) async {
    final json = await _read();
    json.addAll(session.toJson());
    await _write(json);
  }

  @override
  Future<void> clear() async {
    final json = await _read();
    json.remove('accountId');
    json.remove('token');
    await _write(json);
  }

  @override
  Future<String> rememberedUsername() async =>
      '${(await _read())['username'] ?? ''}';

  @override
  Future<void> rememberUsername(String username) async {
    final json = await _read();
    json['username'] = username.trim();
    await _write(json);
  }
}
