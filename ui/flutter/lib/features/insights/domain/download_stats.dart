import '../../tasks/domain/task_record.dart';

class MonthStat {
  const MonthStat({required this.year, required this.month, required this.bytes, required this.count});
  final int year;
  final int month;
  final int bytes;
  final int count;
}

class DomainStat {
  const DomainStat({required this.domain, required this.bytes, required this.count});
  final String domain;
  final int bytes;
  final int count;
}

class DownloadStats {
  const DownloadStats({
    required this.months,
    required this.domains,
    required this.totalBytes,
    required this.totalCount,
    required this.completedCount,
  });

  final List<MonthStat> months;
  final List<DomainStat> domains;
  final int totalBytes;
  final int totalCount;
  final int completedCount;
}

String domainOf(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return '—';
  if (uri.scheme == 'magnet') return 'magnet';
  if (uri.scheme == 'ed2k') return 'ed2k';
  return uri.host.isEmpty ? '—' : uri.host;
}

/// Aggregates the existing task history; no extra storage. A task counts
/// toward the month it finished (or was created), using downloaded bytes.
DownloadStats aggregateDownloadStats(Iterable<TaskRecord> tasks, {DateTime? now, int monthCount = 12}) {
  // Group records already sum their members, so count members only.
  final flat = [
    for (final t in tasks) ...(t.isGroup ? t.members : [t]),
  ];
  final ref = now ?? DateTime.now();
  final monthBytes = <(int, int), int>{};
  final monthCounts = <(int, int), int>{};
  final domainBytes = <String, int>{};
  final domainCounts = <String, int>{};
  var totalBytes = 0;
  var completed = 0;

  for (final task in flat) {
    final bytes = task.downloadedBytes ?? 0;
    totalBytes += bytes;
    if (task.status == TaskStatus.completed) completed++;
    final at = task.doneAt ?? task.createdAt;
    if (at != null) {
      final key = (at.year, at.month);
      monthBytes[key] = (monthBytes[key] ?? 0) + bytes;
      monthCounts[key] = (monthCounts[key] ?? 0) + 1;
    }
    final domain = domainOf(task.url);
    domainBytes[domain] = (domainBytes[domain] ?? 0) + bytes;
    domainCounts[domain] = (domainCounts[domain] ?? 0) + 1;
  }

  final months = <MonthStat>[
    for (var i = monthCount - 1; i >= 0; i--)
      () {
        final d = DateTime(ref.year, ref.month - i);
        final key = (d.year, d.month);
        return MonthStat(year: d.year, month: d.month, bytes: monthBytes[key] ?? 0, count: monthCounts[key] ?? 0);
      }(),
  ];
  final domains = [
    for (final e in domainBytes.entries) DomainStat(domain: e.key, bytes: e.value, count: domainCounts[e.key] ?? 0),
  ]..sort((a, b) => b.bytes.compareTo(a.bytes));

  return DownloadStats(
    months: months,
    domains: domains.take(10).toList(growable: false),
    totalBytes: totalBytes,
    totalCount: flat.length,
    completedCount: completed,
  );
}
