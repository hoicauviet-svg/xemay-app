import '../models/auth/staff_account.dart';

/// Signed-in staff member attached to business writes and change history.
class StaffActor {
  static StaffAccount? current;
  static int _paused = 0;

  static bool get active => current != null && _paused == 0;

  static String get displayName {
    final actor = current;
    if (actor == null) return '';
    final name = actor.fullName.trim();
    return name.isEmpty ? actor.username : name;
  }

  static bool tracks(String collection) =>
      !collection.startsWith('_') &&
      !collection.startsWith('system.') &&
      !collection.startsWith('GiaoDich');

  static Map<String, dynamic> createFields() {
    final actor = current;
    if (actor == null || _paused > 0) return const {};
    return {
      'IdNguoiTao': actor.id,
      'NguoiTao': displayName,
      'TenDangNhapTao': actor.username,
    };
  }

  static Map<String, dynamic> updateFields() {
    final actor = current;
    if (actor == null || _paused > 0) return const {};
    return {
      'IdNguoiCapNhat': actor.id,
      'NguoiCapNhat': displayName,
      'TenDangNhapCapNhat': actor.username,
    };
  }

  static Map<String, dynamic> historyFields() {
    final actor = current;
    if (actor == null || _paused > 0) return const {};
    return {
      'IdNguoiThucHien': actor.id,
      'NguoiThucHien': displayName,
      'TenDangNhapThucHien': actor.username,
    };
  }

  static void stampDocument(
    Map<String, dynamic> document, {
    required bool creating,
  }) {
    if (!active) return;
    if (creating && document['IdNguoiTao'] == null) {
      document.addAll(createFields());
    }
    document.addAll(updateFields());
  }

  static dynamic stampUpdate(dynamic update, {bool upsert = false}) {
    if (!active || update is! Map) return update;
    final map = <String, dynamic>{
      for (final entry in update.entries) '${entry.key}': entry.value,
    };
    final modifiers = [
      for (final key in map.keys)
        if (key.startsWith(r'$')) key,
    ];
    if (modifiers.isEmpty) {
      stampDocument(map, creating: map['IdNguoiTao'] == null);
      return map;
    }
    if (_sessionOnly(map)) return update;

    final onlyInsert =
        modifiers.length == 1 && modifiers.single == r'$setOnInsert';
    if (map[r'$setOnInsert'] is Map) {
      final inserted = <String, dynamic>{
        for (final entry in (map[r'$setOnInsert'] as Map).entries)
          '${entry.key}': entry.value,
      };
      stampDocument(inserted, creating: true);
      map[r'$setOnInsert'] = inserted;
    } else if (upsert) {
      map[r'$setOnInsert'] = createFields();
    }

    if (!onlyInsert) {
      final set = map[r'$set'] is Map
          ? <String, dynamic>{
              for (final entry in (map[r'$set'] as Map).entries)
                '${entry.key}': entry.value,
            }
          : <String, dynamic>{};
      set.addAll(updateFields());
      map[r'$set'] = set;
    }
    return map;
  }

  static Future<T> withoutRecording<T>(Future<T> Function() run) async {
    _paused++;
    try {
      return await run();
    } finally {
      _paused--;
    }
  }

  static bool _sessionOnly(Map<String, dynamic> update) {
    final keys = <String>{};
    for (final entry in update.entries) {
      final key = entry.key;
      if (key != r'$set' && key != r'$unset') return false;
      final fields = entry.value;
      if (fields is! Map) return false;
      keys.addAll(fields.keys.map((field) => '$field'));
    }
    return keys.isNotEmpty &&
        keys.every((key) => key == 'PhienSalt' || key == 'PhienHash');
  }
}
