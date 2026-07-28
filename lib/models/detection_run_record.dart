import 'detection_settings.dart';
import 'test_log_record.dart';

/// Append-only detection result created by preset tuning re-runs.
class DetectionRunRecord {
  const DetectionRunRecord({
    required this.schemaVersion,
    required this.runId,
    required this.testId,
    required this.createdAt,
    required this.detectionEngineVersion,
    required this.settings,
    required this.autoResult,
    required this.comparison,
  });

  final int schemaVersion;
  final String runId;
  final String testId;
  final DateTime createdAt;
  final String detectionEngineVersion;
  final DetectionSettings settings;
  final AutoDetectionResult autoResult;
  final AutoManualComparisonResult comparison;

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': schemaVersion,
      'runId': runId,
      'testId': testId,
      'createdAt': createdAt.toIso8601String(),
      'detectionEngineVersion': detectionEngineVersion,
      'settings': settings.toJson(),
      'autoResult': autoResult.toJson(),
      'comparison': comparison.toJson(),
    };
  }

  factory DetectionRunRecord.fromJson(Map<String, dynamic> json) {
    return DetectionRunRecord(
      schemaVersion: json['schemaVersion'] as int? ?? 1,
      runId: json['runId'] as String? ?? '',
      testId: json['testId'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      detectionEngineVersion:
          json['detectionEngineVersion'] as String? ?? '0.1.0',
      settings: DetectionSettings.fromJson(
        (json['settings'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      autoResult: AutoDetectionResult.fromJson(
        (json['autoResult'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      comparison: AutoManualComparisonResult.fromJson(
        (json['comparison'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
    );
  }
}
