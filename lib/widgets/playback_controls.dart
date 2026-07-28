import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../core/formatters.dart';

/// Local WAV playback controls used while placing manual markers.
class PlaybackControls extends StatelessWidget {
  const PlaybackControls({
    super.key,
    required this.player,
    required this.duration,
  });

  final AudioPlayer player;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: player.positionStream,
      initialData: Duration.zero,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        return Row(
          children: [
            StreamBuilder<PlayerState>(
              stream: player.playerStateStream,
              builder: (context, stateSnapshot) {
                final state = stateSnapshot.data;
                final playing = state?.playing ?? false;
                final complete =
                    state?.processingState == ProcessingState.completed;
                return IconButton.filledTonal(
                  tooltip: playing ? 'Pause' : 'Play',
                  onPressed: () async {
                    if (playing) {
                      await player.pause();
                      return;
                    }
                    if (complete) {
                      await player.seek(Duration.zero);
                    }
                    await player.play();
                  },
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                );
              },
            ),
            IconButton(
              tooltip: 'Restart',
              onPressed: () => player.seek(Duration.zero),
              icon: const Icon(Icons.replay),
            ),
            Expanded(
              child: Slider(
                min: 0,
                max: duration.inMilliseconds <= 0
                    ? 1
                    : duration.inMilliseconds.toDouble(),
                value: position.inMilliseconds
                    .clamp(0, duration.inMilliseconds)
                    .toDouble(),
                onChanged: (value) {
                  player.seek(Duration(milliseconds: value.round()));
                },
              ),
            ),
            SizedBox(
              width: 92,
              child: Text(Formatters.timer(position), textAlign: TextAlign.end),
            ),
          ],
        );
      },
    );
  }
}
