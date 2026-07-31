import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/formatters.dart';
import '../../core/speed_math.dart';
import '../../models/test_log_record.dart';
import '../../models/waveform_data.dart';
import '../../services/audio/wav_pcm_reader.dart';
import '../../services/detection/comparison_service.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/playback_controls.dart';
import '../../widgets/waveform_view.dart';

class WaveformReviewScreen extends StatefulWidget {
  const WaveformReviewScreen({super.key, required this.testId});

  final String testId;

  @override
  State<WaveformReviewScreen> createState() => _WaveformReviewScreenState();
}

class _WaveformReviewScreenState extends State<WaveformReviewScreen> {
  final _reader = const WavPcmReader();
  final _comparison = const ComparisonService();
  final _player = AudioPlayer();
  final _notesController = TextEditingController();

  late Future<_ReviewLoad> _loadFuture;
  int _tipSampleIndex = 0;
  int _rackSampleIndex = 1;
  double _zoom = 2;
  MarkerKind _selectedMarker = MarkerKind.tip;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadFuture = _load();
  }

  @override
  void dispose() {
    _notesController.dispose();
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<_ReviewLoad> _load() async {
    final repository = AppScope.of(context).captureRepository;
    final record = await repository.findRecord(widget.testId);
    if (record == null) {
      throw StateError('Test record not found: ${widget.testId}');
    }
    final waveform = await _reader.read(record.capture.wavFilePath);
    await _player.setFilePath(record.capture.wavFilePath);
    final existing = record.manualResult;
    final hasExistingMarkers =
        existing.tipMarkerSampleIndex != null &&
        existing.rackMarkerSampleIndex != null;
    _tipSampleIndex = hasExistingMarkers
        ? existing.tipMarkerSampleIndex!
        : (waveform.frameCount * 0.10).round();
    _rackSampleIndex = hasExistingMarkers
        ? existing.rackMarkerSampleIndex!
        : (waveform.frameCount * 0.25).round();
    _notesController.text = existing.reviewerNotes ?? '';
    _normalizeMarkers(waveform);
    return _ReviewLoad(record: record, waveform: waveform);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Waveform Review')),
      body: FutureBuilder<_ReviewLoad>(
        future: _loadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || snapshot.data == null) {
            return Center(child: Text(snapshot.error.toString()));
          }

          final load = snapshot.data!;
          final waveform = load.waveform;
          final gapSamples = _rackSampleIndex - _tipSampleIndex;
          final gapMs = SpeedMath.sampleIndexToMilliseconds(
            sampleIndex: gapSamples,
            sampleRateHz: waveform.sampleRateHz,
          );
          final manualMph = SpeedMath.speedMph(
            travelDistanceInches: load.record.input.travelDistanceInches,
            gapSamples: gapSamples,
            sampleRateHz: waveform.sampleRateHz,
          );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SegmentedButton<MarkerKind>(
                segments: const [
                  ButtonSegment(
                    value: MarkerKind.tip,
                    icon: Icon(Icons.ads_click),
                    label: Text('Tip'),
                  ),
                  ButtonSegment(
                    value: MarkerKind.rack,
                    icon: Icon(Icons.grid_4x4),
                    label: Text('Rack'),
                  ),
                ],
                selected: {_selectedMarker},
                onSelectionChanged: (selection) {
                  setState(() => _selectedMarker = selection.first);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.zoom_in),
                  Expanded(
                    child: Slider(
                      min: 1,
                      max: 24,
                      divisions: 23,
                      value: _zoom,
                      label: '${_zoom.toStringAsFixed(0)}x',
                      onChanged: (value) => setState(() => _zoom = value),
                    ),
                  ),
                ],
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final canvasWidth = math.max(
                    constraints.maxWidth,
                    constraints.maxWidth * _zoom,
                  );
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: StreamBuilder<Duration>(
                      stream: _player.positionStream,
                      initialData: Duration.zero,
                      builder: (context, positionSnapshot) {
                        final cursorSample = waveform.millisecondsToSampleIndex(
                          (positionSnapshot.data ?? Duration.zero)
                                  .inMicroseconds /
                              1000.0,
                        );
                        return WaveformView(
                          waveform: waveform,
                          width: canvasWidth,
                          height: 260,
                          cursorSampleIndex: cursorSample,
                          tipSampleIndex: _tipSampleIndex,
                          rackSampleIndex: _rackSampleIndex,
                          selectedMarker: _selectedMarker,
                          onSelectSample: (sample) =>
                              _selectAndMoveNearest(sample, waveform),
                          onDragSample: (sample) =>
                              _moveSelected(sample, waveform),
                        );
                      },
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              PlaybackControls(
                player: _player,
                duration: waveform.info.duration,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  IconButton.outlined(
                    tooltip: '-1 sample',
                    onPressed: () => _nudgeSelected(-1, waveform),
                    icon: const Icon(Icons.keyboard_arrow_left),
                  ),
                  IconButton.outlined(
                    tooltip: '+1 sample',
                    onPressed: () => _nudgeSelected(1, waveform),
                    icon: const Icon(Icons.keyboard_arrow_right),
                  ),
                  OutlinedButton(
                    onPressed: () => _nudgeSelected(
                      -waveform.sampleRateHz ~/ 1000,
                      waveform,
                    ),
                    child: const Text('-1 ms'),
                  ),
                  OutlinedButton(
                    onPressed: () =>
                        _nudgeSelected(waveform.sampleRateHz ~/ 1000, waveform),
                    child: const Text('+1 ms'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _replayAroundMarker(waveform),
                    icon: const Icon(Icons.replay_5),
                    label: const Text('Replay Marker'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _MarkerReadout(
                label: 'Tip',
                sampleIndex: _tipSampleIndex,
                ms: waveform.sampleIndexToMilliseconds(_tipSampleIndex),
              ),
              _MarkerReadout(
                label: 'Rack',
                sampleIndex: _rackSampleIndex,
                ms: waveform.sampleIndexToMilliseconds(_rackSampleIndex),
              ),
              _ReadoutLine(
                label: 'Manual Gap',
                value:
                    '$gapSamples samples | ${Formatters.milliseconds(gapMs)}',
              ),
              _ReadoutLine(
                label: 'Manual Speed',
                value: Formatters.mph(manualMph),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Reviewer Notes'),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _saving ? null : () => _confirm(load),
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: const Text('Confirm Manual Markers'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _selectAndMoveNearest(int sample, WaveformData waveform) {
    final tipDistance = (sample - _tipSampleIndex).abs();
    final rackDistance = (sample - _rackSampleIndex).abs();
    setState(() {
      _selectedMarker = tipDistance <= rackDistance
          ? MarkerKind.tip
          : MarkerKind.rack;
    });
    _moveSelected(sample, waveform);
  }

  void _moveSelected(int sample, WaveformData waveform) {
    setState(() {
      if (_selectedMarker == MarkerKind.tip) {
        _tipSampleIndex = sample.clamp(0, _rackSampleIndex - 1);
      } else {
        _rackSampleIndex = sample.clamp(
          _tipSampleIndex + 1,
          waveform.frameCount - 1,
        );
      }
      _normalizeMarkers(waveform);
    });
  }

  void _nudgeSelected(int samples, WaveformData waveform) {
    final current = _selectedMarker == MarkerKind.tip
        ? _tipSampleIndex
        : _rackSampleIndex;
    _moveSelected(current + samples, waveform);
  }

  Future<void> _replayAroundMarker(WaveformData waveform) async {
    final sample = _selectedMarker == MarkerKind.tip
        ? _tipSampleIndex
        : _rackSampleIndex;
    final markerMs = waveform.sampleIndexToMilliseconds(sample);
    final start = math.max(0, markerMs - 250);
    await _player.seek(Duration(microseconds: (start * 1000).round()));
    await _player.play();
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (mounted) {
      await _player.pause();
    }
  }

  Future<void> _confirm(_ReviewLoad load) async {
    setState(() => _saving = true);
    final waveform = load.waveform;
    final gapSamples = _rackSampleIndex - _tipSampleIndex;
    final manual = ManualReviewResult(
      tipMarkerSampleIndex: _tipSampleIndex,
      rackMarkerSampleIndex: _rackSampleIndex,
      tipMarkerMs: waveform.sampleIndexToMilliseconds(_tipSampleIndex),
      rackMarkerMs: waveform.sampleIndexToMilliseconds(_rackSampleIndex),
      gapSamples: gapSamples,
      gapMs: SpeedMath.sampleIndexToMilliseconds(
        sampleIndex: gapSamples,
        sampleRateHz: waveform.sampleRateHz,
      ),
      speedMph: SpeedMath.speedMph(
        travelDistanceInches: load.record.input.travelDistanceInches,
        gapSamples: gapSamples,
        sampleRateHz: waveform.sampleRateHz,
      ),
      reviewedAt: DateTime.now(),
      reviewerNotes: _notesController.text.trim(),
    );
    final comparison = _comparison.compare(
      autoResult: load.record.autoResult,
      manualResult: manual,
      comparisonMph: load.record.comparison.comparisonMph,
    );
    final updated = load.record.copyWith(
      manualResult: manual,
      comparison: comparison,
    );
    await AppScope.of(context).captureRepository.saveRecord(updated);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(true);
  }

  void _normalizeMarkers(WaveformData waveform) {
    _tipSampleIndex = waveform.clampSampleIndex(_tipSampleIndex);
    _rackSampleIndex = waveform.clampSampleIndex(_rackSampleIndex);
    if (_rackSampleIndex <= _tipSampleIndex) {
      _rackSampleIndex = math.min(waveform.frameCount - 1, _tipSampleIndex + 1);
    }
    if (_rackSampleIndex <= _tipSampleIndex) {
      _tipSampleIndex = math.max(0, _rackSampleIndex - 1);
    }
  }
}

class _ReviewLoad {
  const _ReviewLoad({required this.record, required this.waveform});

  final TestLogRecord record;
  final WaveformData waveform;
}

class _MarkerReadout extends StatelessWidget {
  const _MarkerReadout({
    required this.label,
    required this.sampleIndex,
    required this.ms,
  });

  final String label;
  final int sampleIndex;
  final double ms;

  @override
  Widget build(BuildContext context) {
    return _ReadoutLine(
      label: label,
      value: '$sampleIndex samples | ${Formatters.milliseconds(ms)}',
    );
  }
}

class _ReadoutLine extends StatelessWidget {
  const _ReadoutLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 118,
            child: Text(label, style: Theme.of(context).textTheme.labelLarge),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
