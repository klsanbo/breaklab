import 'dart:math' as math;

import '../../core/speed_math.dart';
import '../../models/detection_settings.dart';
import '../../models/test_log_record.dart';
import '../../models/waveform_data.dart';

/// Deterministic v0.1.0 transient detector for pool break audio.
class BreakLabDetectionEngine {
  const BreakLabDetectionEngine();

  AutoDetectionResult detect({
    required WaveformData waveform,
    required double travelDistanceInches,
    required DetectionSettings settings,
  }) {
    if (waveform.samples.isEmpty || waveform.sampleRateHz <= 0) {
      return AutoDetectionResult.failed(
        gradeReasons: const ['empty_or_invalid_audio'],
      );
    }

    final envelope = _buildEnvelope(waveform);
    if (envelope.isEmpty) {
      return AutoDetectionResult.failed(gradeReasons: const ['empty_envelope']);
    }

    final noiseFloor = _percentile(
      envelope.map((entry) => entry.amplitude).toList(),
      settings.noisePercentile,
    );
    final threshold = math.max(
      settings.minPeakAmplitude,
      noiseFloor * settings.thresholdMultiplier,
    );
    final candidates = _findCandidates(
      envelope: envelope,
      settings: settings,
      threshold: threshold,
      sampleRateHz: waveform.sampleRateHz,
    );

    if (candidates.length < 2) {
      return AutoDetectionResult.failed(
        gradeReasons: [
          'not_enough_transients',
          'threshold_${threshold.toStringAsFixed(4)}',
        ],
      );
    }

    final pair = _choosePair(
      candidates: candidates,
      settings: settings,
      travelDistanceInches: travelDistanceInches,
      sampleRateHz: waveform.sampleRateHz,
    );
    if (pair == null || pair.rack.sampleIndex <= pair.tip.sampleIndex) {
      return AutoDetectionResult.failed(
        gradeReasons: const ['no_valid_ordered_sound_pair'],
      );
    }

    final gapSamples = pair.rack.sampleIndex - pair.tip.sampleIndex;
    final gapMs = SpeedMath.sampleIndexToMilliseconds(
      sampleIndex: gapSamples,
      sampleRateHz: waveform.sampleRateHz,
    );
    final speedMph = SpeedMath.speedMph(
      travelDistanceInches: travelDistanceInches,
      gapSamples: gapSamples,
      sampleRateHz: waveform.sampleRateHz,
    );
    final confidence = pair.confidence.clamp(0.0, 1.0);
    final validPair = confidence >= 0.35;
    if (!validPair) {
      return AutoDetectionResult.failed(
        gradeReasons: const ['low_pair_confidence'],
      );
    }

    final grade = _gradeForPair(pair);
    return AutoDetectionResult(
      tipSampleIndex: pair.tip.sampleIndex,
      rackSampleIndex: pair.rack.sampleIndex,
      tipTimestampMs: waveform.sampleIndexToMilliseconds(pair.tip.sampleIndex),
      rackTimestampMs: waveform.sampleIndexToMilliseconds(
        pair.rack.sampleIndex,
      ),
      gapSamples: gapSamples,
      gapMs: gapMs,
      speedMph: speedMph,
      engineSelfGrade: grade,
      confidence: confidence,
      detectedPairValid: true,
      gradeReasons: [
        'threshold_${threshold.toStringAsFixed(4)}',
        'noise_${noiseFloor.toStringAsFixed(4)}',
        'tip_sharpness_${pair.tip.sharpness.toStringAsFixed(2)}',
        'rack_sharpness_${pair.rack.sharpness.toStringAsFixed(2)}',
        'gap_plausibility_${pair.gapPlausibility.toStringAsFixed(2)}',
      ],
    );
  }

  List<_EnvelopePoint> _buildEnvelope(WaveformData waveform) {
    final samplesPerBucket = math.max(1, waveform.sampleRateHz ~/ 1000);
    final bucketCount = (waveform.samples.length / samplesPerBucket).ceil();
    final envelope = <_EnvelopePoint>[];

    for (var bucket = 0; bucket < bucketCount; bucket++) {
      final start = bucket * samplesPerBucket;
      final end = math.min(start + samplesPerBucket, waveform.samples.length);
      var peak = 0;
      var peakIndex = start;
      for (var index = start; index < end; index++) {
        final amplitude = waveform.samples[index].abs();
        if (amplitude > peak) {
          peak = amplitude;
          peakIndex = index;
        }
      }
      envelope.add(
        _EnvelopePoint(sampleIndex: peakIndex, amplitude: peak / 32768.0),
      );
    }
    return envelope;
  }

  List<_TransientCandidate> _findCandidates({
    required List<_EnvelopePoint> envelope,
    required DetectionSettings settings,
    required double threshold,
    required int sampleRateHz,
  }) {
    final raw = <_TransientCandidate>[];
    final sharpnessWindow = math.max(1, settings.sharpnessWindowMs);

    for (var index = 1; index < envelope.length - 1; index++) {
      final point = envelope[index];
      if (point.amplitude < threshold ||
          point.amplitude < envelope[index - 1].amplitude ||
          point.amplitude < envelope[index + 1].amplitude) {
        continue;
      }

      final noiseStart = math.max(0, index - sharpnessWindow);
      var precedingAverage = 0.0;
      for (var noiseIndex = noiseStart; noiseIndex < index; noiseIndex++) {
        precedingAverage += envelope[noiseIndex].amplitude;
      }
      precedingAverage /= math.max(1, index - noiseStart);
      final sharpness = point.amplitude / math.max(0.002, precedingAverage);
      final amplitudeScore =
          (point.amplitude / math.max(threshold, 0.001)).clamp(0.0, 3.0) / 3.0;
      final sharpnessScore = (sharpness / 8.0).clamp(0.0, 1.0);
      raw.add(
        _TransientCandidate(
          sampleIndex: point.sampleIndex,
          amplitude: point.amplitude,
          sharpness: sharpness,
          score: amplitudeScore * 0.55 + sharpnessScore * 0.45,
        ),
      );
    }

    raw.sort((a, b) => b.score.compareTo(a.score));
    final minDistanceSamples =
        (settings.minPeakSeparationMs * sampleRateHz / 1000).round();
    final selected = <_TransientCandidate>[];
    for (final candidate in raw) {
      final tooClose = selected.any(
        (existing) =>
            (existing.sampleIndex - candidate.sampleIndex).abs() <
            minDistanceSamples,
      );
      if (!tooClose) {
        selected.add(candidate);
      }
    }
    selected.sort((a, b) => a.sampleIndex.compareTo(b.sampleIndex));
    return selected;
  }

  _DetectedPair? _choosePair({
    required List<_TransientCandidate> candidates,
    required DetectionSettings settings,
    required double travelDistanceInches,
    required int sampleRateHz,
  }) {
    final distanceFeet = travelDistanceInches / 12.0;
    final minGapSeconds = distanceFeet / (settings.maxSpeedMph / 0.6818181818);
    final maxGapSeconds = distanceFeet / (settings.minSpeedMph / 0.6818181818);
    final minGapSamples = math.max(1, (minGapSeconds * sampleRateHz).round());
    final maxGapSamples = math.max(
      minGapSamples + 1,
      (maxGapSeconds * sampleRateHz).round(),
    );

    _DetectedPair? best;
    for (var tipIndex = 0; tipIndex < candidates.length; tipIndex++) {
      for (
        var rackIndex = tipIndex + 1;
        rackIndex < candidates.length;
        rackIndex++
      ) {
        final tip = candidates[tipIndex];
        final rack = candidates[rackIndex];
        final gap = rack.sampleIndex - tip.sampleIndex;
        if (gap < minGapSamples || gap > maxGapSamples) {
          continue;
        }
        final gapCenter = (minGapSamples + maxGapSamples) / 2.0;
        final gapRange = math.max(1.0, (maxGapSamples - minGapSamples) / 2.0);
        final gapPlausibility = (1.0 - ((gap - gapCenter).abs() / gapRange))
            .clamp(0.0, 1.0);
        final confidence =
            (tip.score * 0.35 + rack.score * 0.45 + gapPlausibility * 0.20)
                .clamp(0.0, 1.0);
        final pair = _DetectedPair(
          tip: tip,
          rack: rack,
          confidence: confidence,
          gapPlausibility: gapPlausibility,
        );
        if (best == null || pair.confidence > best.confidence) {
          best = pair;
        }
      }
    }
    return best;
  }

  AccuracyGrade _gradeForPair(_DetectedPair pair) {
    final minSharpness = math.min(pair.tip.sharpness, pair.rack.sharpness);
    final minAmplitude = math.min(pair.tip.amplitude, pair.rack.amplitude);
    if (pair.confidence >= 0.86 &&
        minSharpness >= 5.5 &&
        minAmplitude >= 0.16) {
      return AccuracyGrade.excellent;
    }
    if (pair.confidence >= 0.72 &&
        minSharpness >= 3.5 &&
        minAmplitude >= 0.09) {
      return AccuracyGrade.target;
    }
    if (pair.confidence >= 0.50) {
      return AccuracyGrade.fallback;
    }
    return AccuracyGrade.unreliable;
  }

  double _percentile(List<double> values, double percentile) {
    if (values.isEmpty) {
      return 0;
    }
    values.sort();
    final index = (percentile.clamp(0.0, 1.0) * (values.length - 1)).round();
    return values[index];
  }
}

class _EnvelopePoint {
  const _EnvelopePoint({required this.sampleIndex, required this.amplitude});

  final int sampleIndex;
  final double amplitude;
}

class _TransientCandidate {
  const _TransientCandidate({
    required this.sampleIndex,
    required this.amplitude,
    required this.sharpness,
    required this.score,
  });

  final int sampleIndex;
  final double amplitude;
  final double sharpness;
  final double score;
}

class _DetectedPair {
  const _DetectedPair({
    required this.tip,
    required this.rack,
    required this.confidence,
    required this.gapPlausibility,
  });

  final _TransientCandidate tip;
  final _TransientCandidate rack;
  final double confidence;
  final double gapPlausibility;
}
