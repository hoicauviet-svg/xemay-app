import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/app_version.dart';
import '../../models/updates/app_release.dart';
import '../../models/updates/app_version_info.dart';
import '../../services/github_release_history.dart';
import '../widgets/form_section.dart';

const _brandGreen = Color(0xFF176455);
const _muted = Color(0xFF65736B);

/// Version list taken from the repository's GitHub release history.
class VersionHistorySection extends StatefulWidget {
  const VersionHistorySection({super.key, this.loader});
  final ReleaseHistoryLoader? loader;

  @override
  State<VersionHistorySection> createState() => _VersionHistorySectionState();
}

class _VersionHistorySectionState extends State<VersionHistorySection> {
  late final ReleaseHistoryLoader _loader = widget.loader ?? HttpReleaseHistoryLoader();
  List<AppVersionInfo>? _releases;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    // Opening the tab must never depend on GitHub, and widget tests must not
    // reach the network. A provided loader always wins.
    if (widget.loader == null &&
        Platform.environment['FLUTTER_TEST'] == 'true') {
      setState(() {
        _releases = const [];
        _loading = false;
      });
      return;
    }
    try {
      final releases = await _loader.fetch();
      if (!mounted) return;
      setState(() {
        _releases = releases;
        _loading = false;
      });
    } on UpdateException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chưa tải được lịch sử phiên bản từ GitHub.';
        _loading = false;
      });
    }
  }

  String _date(AppVersionInfo info) {
    final value = info.publishedAt;
    return value == null ? '' : DateFormat('dd/MM/yyyy').format(value.toLocal());
  }

  @override
  Widget build(BuildContext context) => FormSection(
    title: 'Các phiên bản đã phát hành',
    children: [
      const Text(
        'Danh sách lấy từ lịch sử phát hành trên GitHub, mới nhất ở trên.',
        style: TextStyle(color: _muted),
      ),
      const SizedBox(height: 16),
      if (_loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_error != null) ...[
        Text(_error!, style: const TextStyle(color: Color(0xFFB5473D))),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const ValueKey('version-history-retry'),
          onPressed: _load,
          icon: const Icon(Icons.refresh),
          label: const Text('Tải lại'),
        ),
      ] else if (_releases == null || _releases!.isEmpty)
        const Text('Chưa có phiên bản nào được phát hành.')
      else
        Column(
          key: const ValueKey('version-history-list'),
          children: [
            for (final info in _releases!)
              _VersionRow(
                info: info,
                date: _date(info),
                current: info.label == AppVersion.label,
              ),
          ],
        ),
    ],
  );
}

class _VersionRow extends StatelessWidget {
  const _VersionRow({
    required this.info,
    required this.date,
    required this.current,
  });
  final AppVersionInfo info;
  final String date;
  final bool current;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('version-row-${info.label}'),
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: current ? _brandGreen.withValues(alpha: .05) : null,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: current
            ? _brandGreen.withValues(alpha: .38)
            : const Color(0xFFE5EAED),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              info.label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (current) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _brandGreen,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'Đang dùng',
                  style: TextStyle(fontSize: 11, color: Colors.white),
                ),
              ),
            ],
            const Spacer(),
            if (date.isNotEmpty)
              Text(date, style: const TextStyle(color: _muted, fontSize: 12)),
          ],
        ),
        if (info.notes.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            info.notes,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, height: 1.4),
          ),
        ],
      ],
    ),
  );
}
