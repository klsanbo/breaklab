import 'package:break_speed_tester/core/speed_math.dart';
import 'package:break_speed_tester/models/test_log_record.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('converts sample indexes to milliseconds at 48 kHz', () {
    expect(
      SpeedMath.sampleIndexToMilliseconds(
        sampleIndex: 24000,
        sampleRateHz: 48000,
      ),
      500,
    );
  });

  test('computes speed from travel distance and sample-index gap', () {
    final mph = SpeedMath.speedMph(
      travelDistanceInches: 100,
      gapSamples: 24000,
      sampleRateHz: 48000,
    );

    expect(mph, closeTo(11.36, 0.01));
  });

  test('maps manual diff thresholds to actual grades', () {
    expect(SpeedMath.actualGradeFromDiff(0.5), AccuracyGrade.excellent);
    expect(SpeedMath.actualGradeFromDiff(1.0), AccuracyGrade.target);
    expect(SpeedMath.actualGradeFromDiff(2.0), AccuracyGrade.fallback);
    expect(SpeedMath.actualGradeFromDiff(2.01), AccuracyGrade.unreliable);
  });
}
