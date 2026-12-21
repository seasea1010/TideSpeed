import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/api/model/downloader_config.dart';
import 'package:gopeed/api/model/virustotal.dart';
import 'package:gopeed/core/common/task_event.dart';

void main() {
  test('virustotal report parses detections and totals', () {
    final report = VirusTotalReport.fromJson({
      'sha256': 'abc',
      'found': true,
      'malicious': 2,
      'suspicious': 1,
      'harmless': 60,
      'undetected': 5,
      'total': 68,
      'detections': [
        {'engine': 'EngineA', 'result': 'Trojan.A'},
      ],
      'lastAnalysisDate': 1700000000,
      'permalink': 'https://www.virustotal.com/gui/file/abc',
    });
    expect(report.detected, 3);
    expect(report.detections.single.engine, 'EngineA');
  });

  test('extension result parses files, findings and upload report', () {
    final result = ExtensionVirusTotalResult.fromJson({
      'identity': 'author@demo',
      'needsUpload': true,
      'files': [
        {
          'name': 'index.js',
          'report': {'sha256': 'abc', 'found': false},
        },
      ],
      'findings': [
        {'file': 'index.js', 'line': 3, 'pattern': 'eval'},
      ],
    });
    expect(result.needsUpload, isTrue);
    expect(result.files.single.report.found, isFalse);
    expect(result.findings.single.pattern, 'eval');
  });

  test('virustotal config round-trips and defaults off', () {
    expect(DownloaderConfig().virusTotal.autoLookup, isFalse);
    expect(VirusTotalConfig.fromJson(null).apiKey, '');
    final config = DownloaderConfig()
      ..virusTotal.apiKey = 'key'
      ..virusTotal.autoLookup = true;
    final restored = DownloaderConfig.fromJson(config.toJson());
    expect(restored.virusTotal.apiKey, 'key');
    expect(restored.virusTotal.autoLookup, isTrue);
  });

  test('virustotal task event parses detection counts', () {
    final event = TaskEvent.fromJson({
      'type': 'task.virustotal',
      'taskId': '1',
      'name': 'file.bin',
      'virusTotalDetected': 3,
      'virusTotalTotal': 68,
    });
    expect(event.type, TaskEventType.virusTotal);
    expect(event.virusTotalDetected, 3);
    expect(event.virusTotalTotal, 68);
  });
}
