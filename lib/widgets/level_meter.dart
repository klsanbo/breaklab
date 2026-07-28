import 'package:flutter/material.dart';

import '../services/audio/pcm_wav_recorder.dart';

/// Displays the live microphone level during PCM WAV capture.
class LevelMeter extends StatelessWidget {
  const LevelMeter({super.key, required this.level});

  final MicLevel level;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = level.normalized > 0.86
        ? colorScheme.error
        : level.normalized > 0.62
        ? Colors.amber.shade700
        : colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: level.normalized,
            minHeight: 18,
            color: color,
            backgroundColor: colorScheme.surfaceContainerHighest,
          ),
        ),
        const SizedBox(height: 8),
        Text('${level.decibels.toStringAsFixed(1)} dBFS'),
      ],
    );
  }
}
