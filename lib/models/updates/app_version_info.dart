/// One published release, read from the repository's GitHub release history.
class AppVersionInfo {
  const AppVersionInfo({
    required this.tag,
    required this.title,
    required this.publishedAt,
    required this.notes,
  });

  final String tag;
  final String title;
  final DateTime? publishedAt;
  final String notes;

  /// `v1.0.1-build.25` becomes `1.0.1+25`, matching [AppVersion.label].
  String get label {
    final match = _tag.firstMatch(tag.trim());
    if (match == null) return tag.trim();
    return '${match.group(1)}+${match.group(2)}';
  }

  static final _tag = RegExp(r'^v?(\d+\.\d+\.\d+)-build\.(\d+)$');

  static AppVersionInfo? fromGitHub(Map<String, dynamic> json) {
    final tag = json['tag_name'];
    if (tag is! String || tag.trim().isEmpty) return null;
    if (json['draft'] == true) return null;
    final name = json['name'];
    final notes = json['body'];
    final published = json['published_at'] ?? json['created_at'];
    return AppVersionInfo(
      tag: tag,
      title: name is String && name.trim().isNotEmpty ? name.trim() : tag.trim(),
      publishedAt: published is String ? DateTime.tryParse(published) : null,
      notes: notes is String ? notes.trim() : '',
    );
  }
}
