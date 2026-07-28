import '../core/capture_constants.dart';
import 'sensitivity_preset.dart';

/// Tunable deterministic detection parameters for one engine run.
class DetectionSettings {
  const DetectionSettings({
    required this.detectionVersion,
    required this.preset,
    required this.thresholdMultiplier,
    required this.minPeakAmplitude,
    required this.minPeakSeparationMs,
    required this.sharpnessWindowMs,
    required this.noisePercentile,
    required this.minSpeedMph,
    required this.maxSpeedMph,
  });

  factory DetectionSettings.forPreset(
    SensitivityPreset preset, {
    String detectionVersion = CaptureConstants.detectionEngineVersion,
  }) {
    return switch (preset) {
      SensitivityPreset.conservative => DetectionSettings(
        detectionVersion: detectionVersion,
        preset: preset,
        thresholdMultiplier: 8.0,
        minPeakAmplitude: 0.14,
        minPeakSeparationMs: 22,
        sharpnessWindowMs: 12,
        noisePercentile: 0.35,
        minSpeedMph: 4,
        maxSpeedMph: 45,
      ),
      SensitivityPreset.normal => DetectionSettings(
        detectionVersion: detectionVersion,
        preset: preset,
        thresholdMultiplier: 5.8,
        minPeakAmplitude: 0.09,
        minPeakSeparationMs: 16,
        sharpnessWindowMs: 10,
        noisePercentile: 0.35,
        minSpeedMph: 4,
        maxSpeedMph: 45,
      ),
      SensitivityPreset.aggressive => DetectionSettings(
        detectionVersion: detectionVersion,
        preset: preset,
        thresholdMultiplier: 4.2,
        minPeakAmplitude: 0.055,
        minPeakSeparationMs: 10,
        sharpnessWindowMs: 8,
        noisePercentile: 0.30,
        minSpeedMph: 4,
        maxSpeedMph: 50,
      ),
    };
  }

  final String detectionVersion;
  final SensitivityPreset preset;
  final double thresholdMultiplier;
  final double minPeakAmplitude;
  final int minPeakSeparationMs;
  final int sharpnessWindowMs;
  final double noisePercentile;
  final double minSpeedMph;
  final double maxSpeedMph;

  DetectionSettings copyWith({
    String? detectionVersion,
    SensitivityPreset? preset,
    double? thresholdMultiplier,
    double? minPeakAmplitude,
    int? minPeakSeparationMs,
    int? sharpnessWindowMs,
    double? noisePercentile,
    double? minSpeedMph,
    double? maxSpeedMph,
  }) {
    return DetectionSettings(
      detectionVersion: detectionVersion ?? this.detectionVersion,
      preset: preset ?? this.preset,
      thresholdMultiplier: thresholdMultiplier ?? this.thresholdMultiplier,
      minPeakAmplitude: minPeakAmplitude ?? this.minPeakAmplitude,
      minPeakSeparationMs: minPeakSeparationMs ?? this.minPeakSeparationMs,
      sharpnessWindowMs: sharpnessWindowMs ?? this.sharpnessWindowMs,
      noisePercentile: noisePercentile ?? this.noisePercentile,
      minSpeedMph: minSpeedMph ?? this.minSpeedMph,
      maxSpeedMph: maxSpeedMph ?? this.maxSpeedMph,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'detectionVersion': detectionVersion,
      'preset': preset.label,
      'thresholdMultiplier': thresholdMultiplier,
      'minPeakAmplitude': minPeakAmplitude,
      'minPeakSeparationMs': minPeakSeparationMs,
      'sharpnessWindowMs': sharpnessWindowMs,
      'noisePercentile': noisePercentile,
      'minSpeedMph': minSpeedMph,
      'maxSpeedMph': maxSpeedMph,
    };
  }

  factory DetectionSettings.fromJson(Map<String, dynamic> json) {
    final preset = SensitivityPreset.fromLabel(json['preset'] as String?);
    final defaults = DetectionSettings.forPreset(preset);
    return DetectionSettings(
      detectionVersion:
          json['detectionVersion'] as String? ?? defaults.detectionVersion,
      preset: preset,
      thresholdMultiplier:
          (json['thresholdMultiplier'] as num?)?.toDouble() ??
          defaults.thresholdMultiplier,
      minPeakAmplitude:
          (json['minPeakAmplitude'] as num?)?.toDouble() ??
          defaults.minPeakAmplitude,
      minPeakSeparationMs:
          json['minPeakSeparationMs'] as int? ?? defaults.minPeakSeparationMs,
      sharpnessWindowMs:
          json['sharpnessWindowMs'] as int? ?? defaults.sharpnessWindowMs,
      noisePercentile:
          (json['noisePercentile'] as num?)?.toDouble() ??
          defaults.noisePercentile,
      minSpeedMph:
          (json['minSpeedMph'] as num?)?.toDouble() ?? defaults.minSpeedMph,
      maxSpeedMph:
          (json['maxSpeedMph'] as num?)?.toDouble() ?? defaults.maxSpeedMph,
    );
  }
}
