import '../../core/speed_math.dart';
import '../../models/test_log_record.dart';

/// Computes auto-vs-manual tuning metrics for one detection result.
class ComparisonService {
  const ComparisonService();

  AutoManualComparisonResult compare({
    required AutoDetectionResult autoResult,
    required ManualReviewResult manualResult,
    double? comparisonMph,
  }) {
    final autoMph = autoResult.speedMph;
    final manualMph = manualResult.speedMph;
    final autoGap = autoResult.gapMs;
    final manualGap = manualResult.gapMs;
    final selfGrade = autoResult.engineSelfGrade;

    if (autoMph == null ||
        manualMph == null ||
        autoGap == null ||
        manualGap == null ||
        selfGrade == null ||
        autoResult.detectedPairValid != true) {
      return const AutoManualComparisonResult(
        mphDiffSigned: null,
        mphDiffAbsolute: null,
        gapDiffMs: null,
        actualGradeFromManualDiff: AccuracyGrade.unreliable,
        selfGradeClaimToleranceMph: null,
        actualDiffWithinSelfGradeClaim: false,
      ).withComparisonMph(comparisonMph);
    }

    final signedDiff = autoMph - manualMph;
    final absoluteDiff = signedDiff.abs();
    final tolerance = selfGrade.claimToleranceMph;
    return AutoManualComparisonResult(
      mphDiffSigned: signedDiff,
      mphDiffAbsolute: absoluteDiff,
      gapDiffMs: autoGap - manualGap,
      actualGradeFromManualDiff: SpeedMath.actualGradeFromDiff(absoluteDiff),
      selfGradeClaimToleranceMph: tolerance,
      actualDiffWithinSelfGradeClaim:
          tolerance != null && absoluteDiff <= tolerance,
      comparisonMph: comparisonMph,
    );
  }
}
