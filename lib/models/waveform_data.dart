import 'dart:typed_data';

import '../core/speed_math.dart';
import 'wav_audio_info.dart';

/// Decoded 48 kHz mono PCM data plus draw-ready waveform peaks.
class WaveformData {
  const WaveformData({
    required this.info,
    required this.samples,
    required this.peaks,
  });

  final WavAudioInfo info;
  final Int16List samples;
  final List<double> peaks;

  int get sampleRateHz => info.sampleRateHz;
  int get frameCount => info.frameCount;
  int get durationMs => info.duration.inMilliseconds;
  String get sourcePath => info.filePath;

  double sampleIndexToMilliseconds(int sampleIndex) {
    return SpeedMath.sampleIndexToMilliseconds(
      sampleIndex: sampleIndex,
      sampleRateHz: sampleRateHz,
    );
  }

  int millisecondsToSampleIndex(double milliseconds) {
    return SpeedMath.millisecondsToSampleIndex(
      milliseconds: milliseconds,
      sampleRateHz: sampleRateHz,
    ).clamp(0, frameCount <= 0 ? 0 : frameCount - 1);
  }

  int clampSampleIndex(int sampleIndex) {
    return sampleIndex.clamp(0, frameCount <= 0 ? 0 : frameCount - 1);
  }
}
