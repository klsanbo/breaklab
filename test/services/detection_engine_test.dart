import 'dart:typed_data';

import 'package:break_speed_tester/models/detection_settings.dart';
import 'package:break_speed_tester/models/sensitivity_preset.dart';
import 'package:break_speed_tester/models/test_log_record.dart';
import 'package:break_speed_tester/models/wav_audio_info.dart';
import 'package:break_speed_tester/models/waveform_data.dart';
import 'package:break_speed_tester/services/detection/break_detection_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('detects two ordered transients from sample indexes', () {
    const sampleRateHz = 48000;
    final samples = Int16List(sampleRateHz);
    for (var index = 0; index < samples.length; index++) {
      samples[index] = (index % 17) - 8;
    }
    samples[9600] = 16000;
    samples[24000] = 22000;

    const engine = BreakDetectionEngine();
    final result = engine.detect(
      waveform: _waveform(samples, sampleRateHz),
      travelDistanceInches: 100,
      settings: DetectionSettings.forPreset(SensitivityPreset.normal),
    );

    expect(result.detectedPairValid, isTrue);
    expect(result.tipSampleIndex, 9600);
    expect(result.rackSampleIndex, 24000);
    expect(result.gapSamples, 14400);
    expect(result.gapMs, 300);
    expect(result.engineSelfGrade, isNot(AccuracyGrade.unreliable));
    expect(result.speedMph, closeTo(18.94, 0.01));
  });

  test('failed detection returns unreliable with nullable speed fields', () {
    const engine = BreakDetectionEngine();
    final result = engine.detect(
      waveform: _waveform(Int16List(48000), 48000),
      travelDistanceInches: 100,
      settings: DetectionSettings.forPreset(SensitivityPreset.normal),
    );

    expect(result.detectedPairValid, isFalse);
    expect(result.engineSelfGrade, AccuracyGrade.unreliable);
    expect(result.gapMs, isNull);
    expect(result.speedMph, isNull);
  });
}

WaveformData _waveform(Int16List samples, int sampleRateHz) {
  return WaveformData(
    info: WavAudioInfo(
      filePath: 'synthetic.wav',
      sampleRateHz: sampleRateHz,
      channelCount: 1,
      bitDepth: 16,
      frameCount: samples.length,
      dataStartByte: 44,
      dataByteLength: samples.length * 2,
      audioFormat: 1,
    ),
    samples: samples,
    peaks: const [],
  );
}
