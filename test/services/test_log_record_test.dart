import 'package:breaklab_tester/core/capture_constants.dart';
import 'package:breaklab_tester/models/break_intent.dart';
import 'package:breaklab_tester/models/device_snapshot.dart';
import 'package:breaklab_tester/models/table_size_preset.dart';
import 'package:breaklab_tester/models/test_log_record.dart';
import 'package:breaklab_tester/models/wav_audio_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('capture-time records keep review and comparison fields nullable', () {
    final record = TestLogRecord.fromWav(
      testId: 'BST-20260728-0001',
      breakNumber: 1,
      recordedAt: DateTime(2026, 7, 28, 12),
      intent: BreakIntent.medium,
      sensitivityPreset: CaptureConstants.defaultSensitivityPreset,
      tableSizePreset: TableSizePreset.bar7.code,
      travelDistanceInches: 36.75,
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

    expect(json['schemaVersion'], 3);
    expect(json['breakNumber'], 1);
    expect(json['input']['tableSizePreset'], '7ft');
    expect(json['input']['intent'], 'medium');
    expect(json['input']['travelDistanceInches'], 36.75);
    expect(json['autoResult']['tipSampleIndex'], isNull);
    expect(json['autoResult']['engineSelfGrade'], isNull);
    expect(json['manualResult']['tipMarkerSampleIndex'], isNull);
    expect(json['comparison']['mphDiffSigned'], isNull);
    expect(json['comparison']['mphDiffAbsolute'], isNull);
    expect(json['comparison']['comparisonMph'], isNull);
  });

  test('schema-v1 records do not gain table size fields when serialized', () {
    final record = TestLogRecord.fromJson({
      'schemaVersion': 1,
      'testId': 'BST-20260728-0002',
      'recordedAt': DateTime(2026, 7, 28, 13).toIso8601String(),
      'appBuildVersion': '0.1.0+1',
      'detectionEngineVersion': '0.1.0',
      'device': const DeviceSnapshot(
        platform: 'android',
        manufacturer: 'Samsung',
        model: 'Galaxy S25 Ultra',
        operatingSystem: 'Android',
        osVersion: '16',
        sdkInt: 36,
      ).toJson(),
      'capture': const TestLogCapture(
        audioEncoding: CaptureConstants.audioEncoding,
        sampleRateHz: 48000,
        bitDepth: 16,
        channels: 1,
        frameCount: 48000,
        durationMs: 1000,
        wavFilePath: '/app/originals/BST-20260728-0002.wav',
        sha256:
            '2ad3f26c6dcfa82f6e23b7f747fd7d9bf1f27b0f14e51e9565ebfb03a427db88',
        immutableOriginal: true,
      ).toJson(),
      'input': {'travelDistanceInches': 100.0, 'sensitivityPreset': 'Normal'},
      'autoResult': const AutoDetectionResult.pending().toJson(),
      'manualResult': const ManualReviewResult.pending().toJson(),
      'comparison': const AutoManualComparisonResult.pending().toJson(),
    });

    final inputJson = record.toJson()['input'] as Map<String, dynamic>;

    expect(record.schemaVersion, 1);
    expect(record.breakNumber, isNull);
    expect(record.input.tableSizePreset, isNull);
    expect(record.input.intent, isNull);
    expect(inputJson.containsKey('tableSizePreset'), isFalse);
    expect(inputJson.containsKey('intent'), isFalse);
    expect(record.toJson().containsKey('breakNumber'), isFalse);
    expect(
      (record.toJson()['comparison'] as Map<String, dynamic>).containsKey(
        'comparisonMph',
      ),
      isFalse,
    );
  });

  test('schema-v2 records without intent still load and stay v2 shaped', () {
    final record = TestLogRecord.fromJson({
      'schemaVersion': 2,
      'testId': 'BST-20260728-0003',
      'recordedAt': DateTime(2026, 7, 28, 14).toIso8601String(),
      'appBuildVersion': '0.1.0+1',
      'detectionEngineVersion': '0.1.0',
      'device': const DeviceSnapshot(
        platform: 'android',
        manufacturer: 'Samsung',
        model: 'Galaxy S25 Ultra',
        operatingSystem: 'Android',
        osVersion: '16',
        sdkInt: 36,
      ).toJson(),
      'capture': const TestLogCapture(
        audioEncoding: CaptureConstants.audioEncoding,
        sampleRateHz: 48000,
        bitDepth: 16,
        channels: 1,
        frameCount: 48000,
        durationMs: 1000,
        wavFilePath: '/app/originals/BST-20260728-0003.wav',
        sha256:
            '3ad3f26c6dcfa82f6e23b7f747fd7d9bf1f27b0f14e51e9565ebfb03a427db88',
        immutableOriginal: true,
      ).toJson(),
      'input': {
        'travelDistanceInches': 36.75,
        'sensitivityPreset': 'Normal',
        'tableSizePreset': '7ft',
      },
      'autoResult': const AutoDetectionResult.pending().toJson(),
      'manualResult': const ManualReviewResult.pending().toJson(),
      'comparison': const AutoManualComparisonResult.pending().toJson(),
    });

    final json = record.toJson();
    final inputJson = json['input'] as Map<String, dynamic>;
    final comparisonJson = json['comparison'] as Map<String, dynamic>;

    expect(record.schemaVersion, 2);
    expect(record.breakNumber, isNull);
    expect(record.input.intent, isNull);
    expect(inputJson['tableSizePreset'], '7ft');
    expect(inputJson.containsKey('intent'), isFalse);
    expect(json.containsKey('breakNumber'), isFalse);
    expect(comparisonJson.containsKey('comparisonMph'), isFalse);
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
      comparisonMph: 18.4,
    );

    final json = comparison.toJson(schemaVersion: 3);

    expect(json['mphDiffSigned'], 0.42);
    expect(json['mphDiffAbsolute'], 0.42);
    expect(json['comparisonMph'], 18.4);
    expect(json['actualDiffWithinSelfGradeClaim'], isTrue);
  });

  test('comparisonMph survives ledger JSON round trip', () {
    final record =
        TestLogRecord.fromWav(
          testId: 'BST-20260728-0004',
          breakNumber: 2,
          recordedAt: DateTime(2026, 7, 28, 15),
          intent: BreakIntent.hard,
          sensitivityPreset: CaptureConstants.defaultSensitivityPreset,
          tableSizePreset: TableSizePreset.bar7.code,
          travelDistanceInches: 36.75,
          device: const DeviceSnapshot(
            platform: 'android',
            manufacturer: 'Samsung',
            model: 'Galaxy S25 Ultra',
            operatingSystem: 'Android',
            osVersion: '16',
            sdkInt: 36,
          ),
          wavInfo: const WavAudioInfo(
            filePath: '/app/originals/BST-20260728-0004.wav',
            sampleRateHz: 48000,
            channelCount: 1,
            bitDepth: 16,
            frameCount: 48000,
            dataStartByte: 44,
            dataByteLength: 96000,
            audioFormat: 1,
          ),
          sha256:
              '4ad3f26c6dcfa82f6e23b7f747fd7d9bf1f27b0f14e51e9565ebfb03a427db88',
        ).copyWith(
          comparison: const AutoManualComparisonResult.pending()
              .withComparisonMph(21.7),
        );

    final reloaded = TestLogRecord.fromJson(record.toJson());

    expect(reloaded.breakNumber, 2);
    expect(reloaded.input.intent, BreakIntent.hard);
    expect(reloaded.comparison.comparisonMph, 21.7);
  });
}
