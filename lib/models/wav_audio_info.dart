/// Header-derived facts about a saved uncompressed PCM WAV original.
class WavAudioInfo {
  const WavAudioInfo({
    required this.filePath,
    required this.sampleRateHz,
    required this.channelCount,
    required this.bitDepth,
    required this.frameCount,
    required this.dataStartByte,
    required this.dataByteLength,
    required this.audioFormat,
  });

  final String filePath;
  final int sampleRateHz;
  final int channelCount;
  final int bitDepth;
  final int frameCount;
  final int dataStartByte;
  final int dataByteLength;
  final int audioFormat;

  Duration get duration {
    if (sampleRateHz <= 0) {
      return Duration.zero;
    }
    return Duration(
      microseconds: (frameCount * Duration.microsecondsPerSecond / sampleRateHz)
          .round(),
    );
  }

  double sampleIndexToMilliseconds(int sampleIndex) {
    return sampleIndex * 1000.0 / sampleRateHz;
  }

  Map<String, dynamic> toJson() {
    return {
      'filePath': filePath,
      'sampleRateHz': sampleRateHz,
      'channelCount': channelCount,
      'bitDepth': bitDepth,
      'frameCount': frameCount,
      'dataStartByte': dataStartByte,
      'dataByteLength': dataByteLength,
      'audioFormat': audioFormat,
      'durationMilliseconds': duration.inMilliseconds,
    };
  }
}
