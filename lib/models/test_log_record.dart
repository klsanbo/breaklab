import '../core/capture_constants.dart';
import 'break_intent.dart';
import 'device_snapshot.dart';
import 'table_size_preset.dart';
import 'wav_audio_info.dart';

/// Engine self-grade values written by the detection engine.
enum AccuracyGrade {
  excellent('Excellent', 0.5),
  target('Target', 1.0),
  fallback('Fallback', 2.0),
  unreliable('Unreliable', null);

  const AccuracyGrade(this.label, this.claimToleranceMph);

  final String label;
  final double? claimToleranceMph;

  static AccuracyGrade fromLabel(String? label) {
    return AccuracyGrade.values.firstWhere(
      (grade) => grade.label == label,
      orElse: () => AccuracyGrade.unreliable,
    );
  }
}

/// Test log record. It is created at capture time and updated later.
class TestLogRecord {
  const TestLogRecord({
    required this.schemaVersion,
    required this.testId,
    required this.breakNumber,
    required this.recordedAt,
    required this.appBuildVersion,
    required this.detectionEngineVersion,
    required this.device,
    required this.capture,
    required this.input,
    required this.autoResult,
    required this.manualResult,
    required this.comparison,
  });

  final int schemaVersion;
  final String testId;
  final int? breakNumber;
  final DateTime recordedAt;
  final String appBuildVersion;
  final String detectionEngineVersion;
  final DeviceSnapshot device;
  final TestLogCapture capture;
  final TestLogInput input;

  /// Nullable fields allow capture records, failed detections, and pending
  /// review states to persist without blocking data collection.
  final AutoDetectionResult autoResult;
  final ManualReviewResult manualResult;
  final AutoManualComparisonResult comparison;

  TestLogRecord copyWith({
    int? schemaVersion,
    String? testId,
    int? breakNumber,
    DateTime? recordedAt,
    String? appBuildVersion,
    String? detectionEngineVersion,
    DeviceSnapshot? device,
    TestLogCapture? capture,
    TestLogInput? input,
    AutoDetectionResult? autoResult,
    ManualReviewResult? manualResult,
    AutoManualComparisonResult? comparison,
  }) {
    return TestLogRecord(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      testId: testId ?? this.testId,
      breakNumber: breakNumber ?? this.breakNumber,
      recordedAt: recordedAt ?? this.recordedAt,
      appBuildVersion: appBuildVersion ?? this.appBuildVersion,
      detectionEngineVersion:
          detectionEngineVersion ?? this.detectionEngineVersion,
      device: device ?? this.device,
      capture: capture ?? this.capture,
      input: input ?? this.input,
      autoResult: autoResult ?? this.autoResult,
      manualResult: manualResult ?? this.manualResult,
      comparison: comparison ?? this.comparison,
    );
  }

  factory TestLogRecord.fromWav({
    required String testId,
    required int breakNumber,
    required DateTime recordedAt,
    required BreakIntent intent,
    required String sensitivityPreset,
    required String tableSizePreset,
    required double travelDistanceInches,
    required DeviceSnapshot device,
    required WavAudioInfo wavInfo,
    required String sha256,
  }) {
    return TestLogRecord(
      schemaVersion: CaptureConstants.captureSchemaVersion,
      testId: testId,
      breakNumber: breakNumber,
      recordedAt: recordedAt,
      appBuildVersion: CaptureConstants.buildVersion,
      detectionEngineVersion: CaptureConstants.detectionEngineVersion,
      device: device,
      capture: TestLogCapture.fromWav(wavInfo: wavInfo, sha256: sha256),
      input: TestLogInput(
        travelDistanceInches: travelDistanceInches,
        sensitivityPreset: sensitivityPreset,
        tableSizePreset: tableSizePreset,
        intent: intent,
      ),
      autoResult: const AutoDetectionResult.pending(),
      manualResult: const ManualReviewResult.pending(),
      comparison: const AutoManualComparisonResult.pending(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': schemaVersion,
      'testId': testId,
      if (schemaVersion >= 3) 'breakNumber': breakNumber,
      'recordedAt': recordedAt.toIso8601String(),
      'appBuildVersion': appBuildVersion,
      'detectionEngineVersion': detectionEngineVersion,
      'device': device.toJson(),
      'capture': capture.toJson(),
      'input': input.toJson(schemaVersion: schemaVersion),
      'autoResult': autoResult.toJson(),
      'manualResult': manualResult.toJson(),
      'comparison': comparison.toJson(schemaVersion: schemaVersion),
    };
  }

  factory TestLogRecord.fromJson(Map<String, dynamic> json) {
    final captureJson = (json['capture'] as Map?)?.cast<String, dynamic>();
    final inputJson = (json['input'] as Map?)?.cast<String, dynamic>();
    return TestLogRecord(
      schemaVersion: json['schemaVersion'] as int? ?? 1,
      testId: json['testId'] as String? ?? '',
      breakNumber: json['breakNumber'] as int?,
      recordedAt:
          DateTime.tryParse(
            json['recordedAt'] as String? ?? json['createdAt'] as String? ?? '',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      appBuildVersion:
          json['appBuildVersion'] as String? ??
          json['buildVersion'] as String? ??
          CaptureConstants.buildVersion,
      detectionEngineVersion:
          json['detectionEngineVersion'] as String? ??
          CaptureConstants.detectionEngineVersion,
      device: DeviceSnapshot.fromJson(
        (json['device'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      capture: captureJson == null
          ? TestLogCapture.fromLegacyJson(json)
          : TestLogCapture.fromJson(captureJson),
      input: inputJson == null
          ? TestLogInput.fromLegacyJson(json)
          : TestLogInput.fromJson(inputJson),
      autoResult: AutoDetectionResult.fromJson(
        (json['autoResult'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      manualResult: ManualReviewResult.fromJson(
        (json['manualResult'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      comparison: AutoManualComparisonResult.fromJson(
        (json['comparison'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
    );
  }
}

/// Immutable WAV capture metadata.
class TestLogCapture {
  const TestLogCapture({
    required this.audioEncoding,
    required this.sampleRateHz,
    required this.bitDepth,
    required this.channels,
    required this.frameCount,
    required this.durationMs,
    required this.wavFilePath,
    required this.sha256,
    required this.immutableOriginal,
  });

  final String audioEncoding;
  final int sampleRateHz;
  final int bitDepth;
  final int channels;
  final int frameCount;
  final int durationMs;
  final String wavFilePath;
  final String sha256;
  final bool immutableOriginal;

  factory TestLogCapture.fromWav({
    required WavAudioInfo wavInfo,
    required String sha256,
  }) {
    return TestLogCapture(
      audioEncoding: CaptureConstants.audioEncoding,
      sampleRateHz: wavInfo.sampleRateHz,
      bitDepth: wavInfo.bitDepth,
      channels: wavInfo.channelCount,
      frameCount: wavInfo.frameCount,
      durationMs: wavInfo.duration.inMilliseconds,
      wavFilePath: wavInfo.filePath,
      sha256: sha256,
      immutableOriginal: true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'audioEncoding': audioEncoding,
      'sampleRateHz': sampleRateHz,
      'bitDepth': bitDepth,
      'channels': channels,
      'frameCount': frameCount,
      'durationMs': durationMs,
      'wavFilePath': wavFilePath,
      'sha256': sha256,
      'immutableOriginal': immutableOriginal,
    };
  }

  factory TestLogCapture.fromJson(Map<String, dynamic> json) {
    return TestLogCapture(
      audioEncoding:
          json['audioEncoding'] as String? ?? CaptureConstants.audioEncoding,
      sampleRateHz:
          json['sampleRateHz'] as int? ?? CaptureConstants.sampleRateHz,
      bitDepth: json['bitDepth'] as int? ?? CaptureConstants.bitDepth,
      channels: json['channels'] as int? ?? CaptureConstants.channelCount,
      frameCount: json['frameCount'] as int? ?? 0,
      durationMs: json['durationMs'] as int? ?? 0,
      wavFilePath: json['wavFilePath'] as String? ?? '',
      sha256: json['sha256'] as String? ?? '',
      immutableOriginal: json['immutableOriginal'] as bool? ?? true,
    );
  }

  factory TestLogCapture.fromLegacyJson(Map<String, dynamic> json) {
    return TestLogCapture(
      audioEncoding:
          json['audioEncoding'] as String? ?? CaptureConstants.audioEncoding,
      sampleRateHz:
          json['actualSampleRateHz'] as int? ?? CaptureConstants.sampleRateHz,
      bitDepth: json['bitDepth'] as int? ?? CaptureConstants.bitDepth,
      channels: json['channelCount'] as int? ?? CaptureConstants.channelCount,
      frameCount: json['frameCount'] as int? ?? 0,
      durationMs: json['durationMilliseconds'] as int? ?? 0,
      wavFilePath: json['originalRecordingPath'] as String? ?? '',
      sha256: json['originalRecordingSha256'] as String? ?? '',
      immutableOriginal: json['immutableOriginal'] as bool? ?? true,
    );
  }
}

/// Inputs supplied to the detection engine.
class TestLogInput {
  const TestLogInput({
    required this.travelDistanceInches,
    required this.sensitivityPreset,
    required this.tableSizePreset,
    required this.intent,
  });

  final double travelDistanceInches;
  final String sensitivityPreset;
  final String? tableSizePreset;
  final BreakIntent? intent;

  Map<String, dynamic> toJson({required int schemaVersion}) {
    final json = {
      'travelDistanceInches': travelDistanceInches,
      'sensitivityPreset': sensitivityPreset,
    };
    if (schemaVersion >= 2) {
      json['tableSizePreset'] = tableSizePreset ?? TableSizePreset.custom.code;
    }
    if (schemaVersion >= 3) {
      json['intent'] = (intent ?? BreakIntent.medium).code;
    }
    return json;
  }

  factory TestLogInput.fromJson(Map<String, dynamic> json) {
    return TestLogInput(
      travelDistanceInches:
          (json['travelDistanceInches'] as num?)?.toDouble() ?? 0,
      sensitivityPreset:
          json['sensitivityPreset'] as String? ??
          CaptureConstants.defaultSensitivityPreset,
      tableSizePreset: json['tableSizePreset'] as String?,
      intent: BreakIntent.fromCodeOrNull(json['intent'] as String?),
    );
  }

  factory TestLogInput.fromLegacyJson(Map<String, dynamic> json) {
    return TestLogInput(
      travelDistanceInches:
          (json['travelDistanceInches'] as num?)?.toDouble() ?? 0,
      sensitivityPreset:
          json['sensitivityPreset'] as String? ??
          CaptureConstants.defaultSensitivityPreset,
      tableSizePreset: null,
      intent: null,
    );
  }
}

/// Detection output. Failed detections are saved as Unreliable with nullable
/// timing and speed fields.
class AutoDetectionResult {
  const AutoDetectionResult({
    required this.tipSampleIndex,
    required this.rackSampleIndex,
    required this.tipTimestampMs,
    required this.rackTimestampMs,
    required this.gapSamples,
    required this.gapMs,
    required this.speedMph,
    required this.engineSelfGrade,
    required this.confidence,
    required this.detectedPairValid,
    required this.gradeReasons,
  });

  const AutoDetectionResult.pending()
    : tipSampleIndex = null,
      rackSampleIndex = null,
      tipTimestampMs = null,
      rackTimestampMs = null,
      gapSamples = null,
      gapMs = null,
      speedMph = null,
      engineSelfGrade = null,
      confidence = null,
      detectedPairValid = null,
      gradeReasons = const [];

  factory AutoDetectionResult.failed({List<String> gradeReasons = const []}) {
    return AutoDetectionResult(
      tipSampleIndex: null,
      rackSampleIndex: null,
      tipTimestampMs: null,
      rackTimestampMs: null,
      gapSamples: null,
      gapMs: null,
      speedMph: null,
      engineSelfGrade: AccuracyGrade.unreliable,
      confidence: 0,
      detectedPairValid: false,
      gradeReasons: gradeReasons,
    );
  }

  final int? tipSampleIndex;
  final int? rackSampleIndex;
  final double? tipTimestampMs;
  final double? rackTimestampMs;
  final int? gapSamples;
  final double? gapMs;
  final double? speedMph;
  final AccuracyGrade? engineSelfGrade;
  final double? confidence;
  final bool? detectedPairValid;
  final List<String> gradeReasons;

  Map<String, dynamic> toJson() {
    return {
      'tipSampleIndex': tipSampleIndex,
      'rackSampleIndex': rackSampleIndex,
      'tipTimestampMs': tipTimestampMs,
      'rackTimestampMs': rackTimestampMs,
      'gapSamples': gapSamples,
      'gapMs': gapMs,
      'speedMph': speedMph,
      'engineSelfGrade': engineSelfGrade?.label,
      'confidence': confidence,
      'detectedPairValid': detectedPairValid,
      'gradeReasons': gradeReasons,
    };
  }

  factory AutoDetectionResult.fromJson(Map<String, dynamic> json) {
    return AutoDetectionResult(
      tipSampleIndex: json['tipSampleIndex'] as int?,
      rackSampleIndex: json['rackSampleIndex'] as int?,
      tipTimestampMs: (json['tipTimestampMs'] as num?)?.toDouble(),
      rackTimestampMs: (json['rackTimestampMs'] as num?)?.toDouble(),
      gapSamples: json['gapSamples'] as int?,
      gapMs: (json['gapMs'] as num?)?.toDouble(),
      speedMph: (json['speedMph'] as num?)?.toDouble(),
      engineSelfGrade: json['engineSelfGrade'] == null
          ? null
          : AccuracyGrade.fromLabel(json['engineSelfGrade'] as String?),
      confidence: (json['confidence'] as num?)?.toDouble(),
      detectedPairValid: json['detectedPairValid'] as bool?,
      gradeReasons: (json['gradeReasons'] as List?)?.cast<String>() ?? const [],
    );
  }
}

/// Human-reviewed ground-truth marker result.
class ManualReviewResult {
  const ManualReviewResult({
    required this.tipMarkerSampleIndex,
    required this.rackMarkerSampleIndex,
    required this.tipMarkerMs,
    required this.rackMarkerMs,
    required this.gapSamples,
    required this.gapMs,
    required this.speedMph,
    required this.reviewedAt,
    required this.reviewerNotes,
  });

  const ManualReviewResult.pending()
    : tipMarkerSampleIndex = null,
      rackMarkerSampleIndex = null,
      tipMarkerMs = null,
      rackMarkerMs = null,
      gapSamples = null,
      gapMs = null,
      speedMph = null,
      reviewedAt = null,
      reviewerNotes = null;

  final int? tipMarkerSampleIndex;
  final int? rackMarkerSampleIndex;
  final double? tipMarkerMs;
  final double? rackMarkerMs;
  final int? gapSamples;
  final double? gapMs;
  final double? speedMph;
  final DateTime? reviewedAt;
  final String? reviewerNotes;

  Map<String, dynamic> toJson() {
    return {
      'tipMarkerSampleIndex': tipMarkerSampleIndex,
      'rackMarkerSampleIndex': rackMarkerSampleIndex,
      'tipMarkerMs': tipMarkerMs,
      'rackMarkerMs': rackMarkerMs,
      'gapSamples': gapSamples,
      'gapMs': gapMs,
      'speedMph': speedMph,
      'reviewedAt': reviewedAt?.toIso8601String(),
      'reviewerNotes': reviewerNotes,
    };
  }

  factory ManualReviewResult.fromJson(Map<String, dynamic> json) {
    return ManualReviewResult(
      tipMarkerSampleIndex: json['tipMarkerSampleIndex'] as int?,
      rackMarkerSampleIndex: json['rackMarkerSampleIndex'] as int?,
      tipMarkerMs: (json['tipMarkerMs'] as num?)?.toDouble(),
      rackMarkerMs: (json['rackMarkerMs'] as num?)?.toDouble(),
      gapSamples: json['gapSamples'] as int?,
      gapMs: (json['gapMs'] as num?)?.toDouble(),
      speedMph: (json['speedMph'] as num?)?.toDouble(),
      reviewedAt: DateTime.tryParse(json['reviewedAt'] as String? ?? ''),
      reviewerNotes: json['reviewerNotes'] as String?,
    );
  }
}

/// Auto-vs-manual comparison used to tune grade honesty.
class AutoManualComparisonResult {
  const AutoManualComparisonResult({
    required this.mphDiffSigned,
    required this.mphDiffAbsolute,
    required this.gapDiffMs,
    required this.actualGradeFromManualDiff,
    required this.selfGradeClaimToleranceMph,
    required this.actualDiffWithinSelfGradeClaim,
    this.comparisonMph,
  });

  const AutoManualComparisonResult.pending()
    : mphDiffSigned = null,
      mphDiffAbsolute = null,
      gapDiffMs = null,
      actualGradeFromManualDiff = null,
      selfGradeClaimToleranceMph = null,
      actualDiffWithinSelfGradeClaim = null,
      comparisonMph = null;

  final double? mphDiffSigned;
  final double? mphDiffAbsolute;
  final double? gapDiffMs;
  final AccuracyGrade? actualGradeFromManualDiff;
  final double? selfGradeClaimToleranceMph;
  final bool? actualDiffWithinSelfGradeClaim;
  final double? comparisonMph;

  AutoManualComparisonResult withComparisonMph(double? value) {
    return AutoManualComparisonResult(
      mphDiffSigned: mphDiffSigned,
      mphDiffAbsolute: mphDiffAbsolute,
      gapDiffMs: gapDiffMs,
      actualGradeFromManualDiff: actualGradeFromManualDiff,
      selfGradeClaimToleranceMph: selfGradeClaimToleranceMph,
      actualDiffWithinSelfGradeClaim: actualDiffWithinSelfGradeClaim,
      comparisonMph: value,
    );
  }

  Map<String, dynamic> toJson({int schemaVersion = 1}) {
    final json = {
      'mphDiffSigned': mphDiffSigned,
      'mphDiffAbsolute': mphDiffAbsolute,
      'gapDiffMs': gapDiffMs,
      'actualGradeFromManualDiff': actualGradeFromManualDiff?.label,
      'selfGradeClaimToleranceMph': selfGradeClaimToleranceMph,
      'actualDiffWithinSelfGradeClaim': actualDiffWithinSelfGradeClaim,
    };
    if (schemaVersion >= 3) {
      json['comparisonMph'] = comparisonMph;
    }
    return json;
  }

  factory AutoManualComparisonResult.fromJson(Map<String, dynamic> json) {
    return AutoManualComparisonResult(
      mphDiffSigned: (json['mphDiffSigned'] as num?)?.toDouble(),
      mphDiffAbsolute: (json['mphDiffAbsolute'] as num?)?.toDouble(),
      gapDiffMs: (json['gapDiffMs'] as num?)?.toDouble(),
      actualGradeFromManualDiff: json['actualGradeFromManualDiff'] == null
          ? null
          : AccuracyGrade.fromLabel(
              json['actualGradeFromManualDiff'] as String?,
            ),
      selfGradeClaimToleranceMph: (json['selfGradeClaimToleranceMph'] as num?)
          ?.toDouble(),
      actualDiffWithinSelfGradeClaim:
          json['actualDiffWithinSelfGradeClaim'] as bool?,
      comparisonMph: (json['comparisonMph'] as num?)?.toDouble(),
    );
  }
}
