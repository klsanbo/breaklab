import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../models/waveform_data.dart';
import 'wav_inspector.dart';

/// Decodes immutable PCM WAV originals for waveform review and detection.
class WavPcmReader {
  const WavPcmReader({WavInspector inspector = const WavInspector()})
    : _inspector = inspector;

  final WavInspector _inspector;

  Future<WaveformData> read(
    String filePath, {
    int targetPeakCount = 2800,
  }) async {
    final bytes = await File(filePath).readAsBytes();
    final info = _inspector.inspectBytes(bytes, filePath: filePath);
    final samples = Int16List(info.frameCount);
    final data = ByteData.sublistView(bytes);

    var offset = info.dataStartByte;
    for (var index = 0; index < info.frameCount; index++) {
      samples[index] = data.getInt16(offset, Endian.little);
      offset += 2;
    }

    return WaveformData(
      info: info,
      samples: samples,
      peaks: _buildPeaks(samples, targetPeakCount),
    );
  }

  List<double> _buildPeaks(Int16List samples, int targetPeakCount) {
    if (samples.isEmpty) {
      return const [0];
    }
    final bucketCount = math.max(1, math.min(targetPeakCount, samples.length));
    final samplesPerBucket = samples.length / bucketCount;
    final peaks = List<double>.filled(bucketCount, 0);

    for (var bucket = 0; bucket < bucketCount; bucket++) {
      final start = (bucket * samplesPerBucket).floor();
      final end = math.max(
        start + 1,
        ((bucket + 1) * samplesPerBucket).floor(),
      );
      var peak = 0;
      for (var index = start; index < end && index < samples.length; index++) {
        final amplitude = samples[index].abs();
        if (amplitude > peak) {
          peak = amplitude;
        }
      }
      peaks[bucket] = (peak / 32768.0).clamp(0.0, 1.0);
    }
    return peaks;
  }
}
