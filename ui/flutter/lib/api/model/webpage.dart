/// Site download ("save page as") job state returned by the backend.
/// Mirrors pkg/download.WebpageJob.
class WebpageJob {
  const WebpageJob({
    required this.id,
    this.url = '',
    this.status = 'running',
    this.dir = '',
    this.file = '',
    this.total = 0,
    this.completed = 0,
    this.failed = const [],
    this.error = '',
  });

  final String id;
  final String url;

  /// running / done / error
  final String status;

  /// Requested directory while running, created zip path once done.
  final String dir;

  /// Created zip path once done.
  final String file;
  final int total;
  final int completed;
  final List<WebpageFailure> failed;
  final String error;

  bool get isRunning => status == 'running';
  bool get isDone => status == 'done';
  bool get isError => status == 'error';

  /// Finished resources (saved or failed) out of [total].
  int get finished => completed + failed.length;

  factory WebpageJob.fromJson(Map<String, dynamic> json) {
    return WebpageJob(
      id: json['id'] as String? ?? '',
      url: json['url'] as String? ?? '',
      status: json['status'] as String? ?? 'running',
      dir: json['dir'] as String? ?? '',
      file: json['file'] as String? ?? '',
      total: json['total'] as int? ?? 0,
      completed: json['completed'] as int? ?? 0,
      failed: (json['failed'] as List<dynamic>? ?? const [])
          .map((e) => WebpageFailure.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      error: json['error'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'url': url,
    'status': status,
    'dir': dir,
    'file': file,
    'total': total,
    'completed': completed,
    'failed': failed.map((e) => e.toJson()).toList(growable: false),
    'error': error,
  };
}

class WebpageFailure {
  const WebpageFailure({required this.url, required this.reason});

  final String url;
  final String reason;

  factory WebpageFailure.fromJson(Map<String, dynamic> json) {
    return WebpageFailure(url: json['url'] as String? ?? '', reason: json['reason'] as String? ?? '');
  }

  Map<String, dynamic> toJson() => {'url': url, 'reason': reason};
}

/// Options for starting a site download. Mirrors
/// pkg/download.WebpageRequest.
class WebpageRequest {
  const WebpageRequest({
    required this.url,
    this.dir = '',
    this.name = '',
    this.mode = 'full',
    this.exclude = const [],
    this.sameDomainOnly = false,
    this.maxResources = 0,
    this.maxResourceBytes = 0,
    this.maxTotalBytes = 0,
    this.concurrency = 0,
  });

  final String url;
  final String dir;
  final String name;

  /// full / html
  final String mode;

  /// Resource categories to skip: images, styles, scripts, fonts,
  /// media, frames, other.
  final List<String> exclude;
  final bool sameDomainOnly;
  final int maxResources;
  final int maxResourceBytes;
  final int maxTotalBytes;
  final int concurrency;

  Map<String, dynamic> toJson() => {
    'url': url,
    if (dir.isNotEmpty) 'dir': dir,
    if (name.isNotEmpty) 'name': name,
    'mode': mode,
    if (exclude.isNotEmpty) 'exclude': exclude,
    'sameDomainOnly': sameDomainOnly,
    if (maxResources > 0) 'maxResources': maxResources,
    if (maxResourceBytes > 0) 'maxResourceBytes': maxResourceBytes,
    if (maxTotalBytes > 0) 'maxTotalBytes': maxTotalBytes,
    if (concurrency > 0) 'concurrency': concurrency,
  };

  factory WebpageRequest.fromJson(Map<String, dynamic> json) {
    return WebpageRequest(
      url: json['url'] as String? ?? '',
      dir: json['dir'] as String? ?? '',
      name: json['name'] as String? ?? '',
      mode: json['mode'] as String? ?? 'full',
      exclude: (json['exclude'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(growable: false),
      sameDomainOnly: json['sameDomainOnly'] as bool? ?? false,
      maxResources: json['maxResources'] as int? ?? 0,
      maxResourceBytes: json['maxResourceBytes'] as int? ?? 0,
      maxTotalBytes: json['maxTotalBytes'] as int? ?? 0,
      concurrency: json['concurrency'] as int? ?? 0,
    );
  }
}
