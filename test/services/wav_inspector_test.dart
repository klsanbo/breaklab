import 'dart:typed_data';

import 'package:break_speed_tester/services/audio/wav_inspector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts 48 kHz mono 16-bit PCM WAV and maps sample indexes to ms', () {
    const inspector = WavInspector();
    final bytes = _buildPcmWav(
      sampleRateHz: 48000,
      channels: 1,
      bitDepth: 16,
      frameCount: 48000,
    );

    final info = inspector.inspectBytes(bytes, filePath: 'sample.wav');

    expect(info.sampleRateHz, 48000);
    expect(info.channelCount, 1);
    expect(info.bitDepth, 16);
    expect(info.frameCount, 48000);
    expect(info.duration.inMilliseconds, 1000);
    expect(info.sampleIndexToMilliseconds(24000), 500);
  });

  test('rejects compressed or mismatched capture formats', () {
    const inspector = WavInspector();

    expect(
      () => inspector.inspectBytes(
        _buildPcmWav(sampleRateHz: 44100, channels: 1, bitDepth: 16),
        filePath: 'wrong-rate.wav',
      ),
      throwsFormatException,
    );
    expect(
      () => inspector.inspectBytes(
        _buildPcmWav(sampleRateHz: 48000, channels: 2, bitDepth: 16),
        filePath: 'stereo.wav',
      ),
      throwsFormatException,
    );
    expect(
      () => inspector.inspectBytes(
        _buildPcmWav(
          sampleRateHz: 48000,
          channels: 1,
          bitDepth: 16,
          audioFormat: 3,
        ),
        filePath: 'float.wav',
      ),
      throwsFormatException,
    );
  });
}

Uint8List _buildPcmWav({
  required int sampleRateHz,
  required int channels,
  required int bitDepth,
  int frameCount = 32,
  int audioFormat = 1,
}) {
  final bytesPerSample = bitDepth ~/ 8;
  final blockAlign = channels * bytesPerSample;
  final byteRate = sampleRateHz * blockAlign;
  final dataByteLength = frameCount * blockAlign;
  final totalLength = 44 + dataByteLength;
  final bytes = Uint8List(totalLength);
  final data = ByteData.sublistView(bytes);

  _writeAscii(bytes, 0, 'RIFF');
  data.setUint32(4, totalLength - 8, Endian.little);
  _writeAscii(bytes, 8, 'WAVE');
  _writeAscii(bytes, 12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, audioFormat, Endian.little);
  data.setUint16(22, channels, Endian.little);
  data.setUint32(24, sampleRateHz, Endian.little);
  data.setUint32(28, byteRate, Endian.little);
  data.setUint16(32, blockAlign, Endian.little);
  data.setUint16(34, bitDepth, Endian.little);
  _writeAscii(bytes, 36, 'data');
  data.setUint32(40, dataByteLength, Endian.little);
  return bytes;
}

void _writeAscii(Uint8List bytes, int offset, String value) {
  for (var i = 0; i < value.length; i++) {
    bytes[offset + i] = value.codeUnitAt(i);
  }
}
