import 'package:break_speed_tester/core/capture_constants.dart';
import 'package:break_speed_tester/models/device_snapshot.dart';
import 'package:break_speed_tester/models/test_log_record.dart';
import 'package:break_speed_tester/models/wav_audio_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('capture-time records keep review and comparison fields nullable', () {
    final record = TestLogRecord.fromWav(
      testId: 'BST-20260728-0001',
      recordedAt: DateTime(2026, 7, 28, 12),
      sensitivityPreset: CaptureConstants.defaultSensitivityPreset,
      travelDistanceInches: 100,
      device: const DeviceSnapshot(
        platform: 'android',
        manufacturer: 'Samsung',
        model: 'Galaxy S25 Ultra',
        operatingSystem: 'Android',
        osVersion: '16',
        sdkInt: 36,
      ),
      wavInfo: const WavAudioInfo(
        filePath: '/app/originals/BST-20260728-0001.wav',
        sampleRateHz: 48000,
        channelCount: 1,
        bitDepth: 16,
        frameCount: 48000,
        dataStartByte: 44,
        dataByteLength: 96000,
        audioFormat: 1,
      ),
      sha256:
          '1ad3f26c6dcfa82f6e23b7f747fd7d9bf1f27b0f14e51e9565ebfb03a427db88',
    );

    final json = record.toJson();

    expect(json['schemaVersion'], 1);
    expect(json['autoResult']['tipSampleIndex'], isNull);
    expect(json['autoResult']['engineSelfGrade'], isNull);
    expect(json['manualResult']['tipMarkerSampleIndex'], isNull);
    expect(json['comparison']['mphDiffSigned'], isNull);
    expect(json['comparison']['mphDiffAbsolute'], isNull);
  });

  test('failed detections save as unreliable with nullable speed fields', () {
    final failed = AutoDetectionResult.failed(
      gradeReasons: const ['no_valid_sound_pair'],
    );
    final json = failed.toJson();

    expect(json['detectedPairValid'], isFalse);
    expect(json['engineSelfGrade'], 'Unreliable');
    expect(json['gapMs'], isNull);
    expect(json['speedMph'], isNull);
    expect(json['gradeReasons'], ['no_valid_sound_pair']);
  });

  test('comparison stores signed and absolute mph differences', () {
    const comparison = AutoManualComparisonResult(
      mphDiffSigned: 0.42,
      mphDiffAbsolute: 0.42,
      gapDiffMs: -3.5,
      actualGradeFromManualDiff: AccuracyGrade.excellent,
      selfGradeClaimToleranceMph: 1.0,
      actualDiffWithinSelfGradeClaim: true,
    );

    final json = comparison.toJson();

    expect(json['mphDiffSigned'], 0.42);
    expect(json['mphDiffAbsolute'], 0.42);
    expect(json['actualDiffWithinSelfGradeClaim'], isTrue);
  });
}
