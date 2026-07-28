import 'package:break_speed_tester/models/detection_run_record.dart';
import 'package:break_speed_tester/models/detection_settings.dart';
import 'package:break_speed_tester/models/sensitivity_preset.dart';
import 'package:break_speed_tester/models/test_log_record.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('serializes append-only detection re-run records', () {
    final run = DetectionRunRecord(
      schemaVersion: 1,
      runId: 'BST-20260728-0001-RUN-20260728150000123000-0001',
      testId: 'BST-20260728-0001',
      createdAt: DateTime(2026, 7, 28, 15),
      detectionEngineVersion: '0.1.1',
      settings: DetectionSettings.forPreset(
        SensitivityPreset.aggressive,
        detectionVersion: '0.1.1',
      ),
      autoResult: const AutoDetectionResult(
        tipSampleIndex: 9600,
        rackSampleIndex: 24000,
        tipTimestampMs: 200,
        rackTimestampMs: 500,
        gapSamples: 14400,
        gapMs: 300,
        speedMph: 18.94,
        engineSelfGrade: AccuracyGrade.target,
        confidence: 0.78,
        detectedPairValid: true,
        gradeReasons: ['threshold_0.0900'],
      ),
      comparison: const AutoManualComparisonResult(
        mphDiffSigned: 0.4,
        mphDiffAbsolute: 0.4,
        gapDiffMs: -7.2,
        actualGradeFromManualDiff: AccuracyGrade.excellent,
        selfGradeClaimToleranceMph: 1.0,
        actualDiffWithinSelfGradeClaim: true,
      ),
    );

    final decoded = DetectionRunRecord.fromJson(run.toJson());

    expect(decoded.schemaVersion, 1);
    expect(decoded.runId, run.runId);
    expect(decoded.testId, run.testId);
    expect(decoded.detectionEngineVersion, '0.1.1');
    expect(decoded.settings.preset, SensitivityPreset.aggressive);
    expect(decoded.autoResult.tipSampleIndex, 9600);
    expect(decoded.comparison.mphDiffSigned, 0.4);
  });
}
