/// VirusTotal scan result returned by the backend. Mirrors
/// pkg/virustotal.Report and pkg/download.ExtensionVirusTotalResult.
class VirusTotalReport {
  const VirusTotalReport({
    required this.sha256,
    required this.found,
    this.malicious = 0,
    this.suspicious = 0,
    this.harmless = 0,
    this.undetected = 0,
    this.total = 0,
    this.detections = const [],
    this.lastAnalysisDate = 0,
    this.meaningfulName = '',
    this.permalink = '',
    this.checkedAt = 0,
  });

  final String sha256;
  final bool found;
  final int malicious;
  final int suspicious;
  final int harmless;
  final int undetected;
  final int total;
  final List<VirusTotalDetection> detections;
  final int lastAnalysisDate;
  final String meaningfulName;
  final String permalink;
  final int checkedAt;

  int get detected => malicious + suspicious;

  factory VirusTotalReport.fromJson(Map<String, dynamic> json) {
    return VirusTotalReport(
      sha256: json['sha256'] as String? ?? '',
      found: json['found'] as bool? ?? false,
      malicious: json['malicious'] as int? ?? 0,
      suspicious: json['suspicious'] as int? ?? 0,
      harmless: json['harmless'] as int? ?? 0,
      undetected: json['undetected'] as int? ?? 0,
      total: json['total'] as int? ?? 0,
      detections: (json['detections'] as List<dynamic>? ?? const [])
          .map((e) => VirusTotalDetection.fromJson(e as Map<String, dynamic>))
          .toList(),
      lastAnalysisDate: json['lastAnalysisDate'] as int? ?? 0,
      meaningfulName: json['meaningfulName'] as String? ?? '',
      permalink: json['permalink'] as String? ?? '',
      checkedAt: json['checkedAt'] as int? ?? 0,
    );
  }
}

class VirusTotalDetection {
  const VirusTotalDetection({required this.engine, required this.result});

  final String engine;
  final String result;

  factory VirusTotalDetection.fromJson(Map<String, dynamic> json) {
    return VirusTotalDetection(engine: json['engine'] as String? ?? '', result: json['result'] as String? ?? '');
  }
}

class ExtensionVirusTotalFile {
  const ExtensionVirusTotalFile({required this.name, required this.report});

  final String name;
  final VirusTotalReport report;

  factory ExtensionVirusTotalFile.fromJson(Map<String, dynamic> json) {
    return ExtensionVirusTotalFile(
      name: json['name'] as String? ?? '',
      report: VirusTotalReport.fromJson(json['report'] as Map<String, dynamic>? ?? const {}),
    );
  }
}

class VirusTotalStaticFinding {
  const VirusTotalStaticFinding({required this.file, required this.line, required this.pattern});

  final String file;
  final int line;
  final String pattern;

  factory VirusTotalStaticFinding.fromJson(Map<String, dynamic> json) {
    return VirusTotalStaticFinding(
      file: json['file'] as String? ?? '',
      line: json['line'] as int? ?? 0,
      pattern: json['pattern'] as String? ?? '',
    );
  }
}

class ExtensionVirusTotalResult {
  const ExtensionVirusTotalResult({
    required this.identity,
    this.files = const [],
    this.findings = const [],
    this.uploadReport,
    this.needsUpload = false,
  });

  final String identity;
  final List<ExtensionVirusTotalFile> files;
  final List<VirusTotalStaticFinding> findings;
  final VirusTotalReport? uploadReport;
  final bool needsUpload;

  int get detected => files.fold(0, (sum, file) => sum + file.report.detected) + (uploadReport?.detected ?? 0);

  factory ExtensionVirusTotalResult.fromJson(Map<String, dynamic> json) {
    return ExtensionVirusTotalResult(
      identity: json['identity'] as String? ?? '',
      files: (json['files'] as List<dynamic>? ?? const [])
          .map((e) => ExtensionVirusTotalFile.fromJson(e as Map<String, dynamic>))
          .toList(),
      findings: (json['findings'] as List<dynamic>? ?? const [])
          .map((e) => VirusTotalStaticFinding.fromJson(e as Map<String, dynamic>))
          .toList(),
      uploadReport: json['uploadReport'] == null
          ? null
          : VirusTotalReport.fromJson(json['uploadReport'] as Map<String, dynamic>),
      needsUpload: json['needsUpload'] as bool? ?? false,
    );
  }
}
