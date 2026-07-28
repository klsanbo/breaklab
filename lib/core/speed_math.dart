import '../models/test_log_record.dart';

/// Shared sample-index timing and break-speed math.
class SpeedMath {
  const SpeedMath._();

  static double sampleIndexToMilliseconds({
    required int sampleIndex,
    required int sampleRateHz,
  }) {
    if (sampleRateHz <= 0) {
      return 0;
    }
    return sampleIndex * 1000.0 / sampleRateHz;
  }

  static int millisecondsToSampleIndex({
    required double milliseconds,
    required int sampleRateHz,
  }) {
    return (milliseconds * sampleRateHz / 1000).round();
  }

  static double speedMph({
    required double travelDistanceInches,
    required int gapSamples,
    required int sampleRateHz,
  }) {
    if (travelDistanceInches <= 0 || gapSamples <= 0 || sampleRateHz <= 0) {
      return 0;
    }
    final distanceFeet = travelDistanceInches / 12.0;
    final seconds = gapSamples / sampleRateHz;
    final feetPerSecond = distanceFeet / seconds;
    return feetPerSecond * 0.6818181818;
  }

  static AccuracyGrade actualGradeFromDiff(double? mphDiffAbsolute) {
    if (mphDiffAbsolute == null) {
      return AccuracyGrade.unreliable;
    }
    if (mphDiffAbsolute <= AccuracyGrade.excellent.claimToleranceMph!) {
      return AccuracyGrade.excellent;
    }
    if (mphDiffAbsolute <= AccuracyGrade.target.claimToleranceMph!) {
      return AccuracyGrade.target;
    }
    if (mphDiffAbsolute <= AccuracyGrade.fallback.claimToleranceMph!) {
      return AccuracyGrade.fallback;
    }
    return AccuracyGrade.unreliable;
  }
}
