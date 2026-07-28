import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/capture_constants.dart';
import '../../core/formatters.dart';
import '../../models/detection_run_record.dart';
import '../../models/detection_settings.dart';
import '../../models/sensitivity_preset.dart';
import '../../models/test_log_record.dart';
import '../../services/audio/wav_pcm_reader.dart';
import '../../services/detection/breaklab_detection_engine.dart';
import '../../services/detection/comparison_service.dart';
import '../../widgets/app_scope.dart';

class PresetTuningScreen extends StatefulWidget {
  const PresetTuningScreen({super.key});

  @override
  State<PresetTuningScreen> createState() => _PresetTuningScreenState();
}

class _PresetTuningScreenState extends State<PresetTuningScreen> {
  final _versionController = TextEditingController(text: '0.1.1');
  final _reader = const WavPcmReader();
  final _engine = const BreakLabDetectionEngine();
  final _comparison = const ComparisonService();

  late Future<_TuningLoad> _loadFuture;
  SensitivityPreset _preset = SensitivityPreset.normal;
  late DetectionSettings _settings;
  bool _running = false;
  int _processed = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _settings = DetectionSettings.forPreset(
      _preset,
      detectionVersion: _versionController.text,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadFuture = _load();
  }

  @override
  void dispose() {
    _versionController.dispose();
    super.dispose();
  }

  Future<_TuningLoad> _load() async {
    final repository = AppScope.of(context).captureRepository;
    final records = await repository.loadRecords();
    final runs = await repository.loadDetectionRuns();
    return _TuningLoad(records: records, runs: runs);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Preset Tuning')),
      body: FutureBuilder<_TuningLoad>(
        future: _loadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final load =
              snapshot.data ?? const _TuningLoad(records: [], runs: []);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SettingsPanel(
                versionController: _versionController,
                preset: _preset,
                settings: _settings,
                onVersionChanged: _updateVersion,
                onPresetChanged: _updatePreset,
                onSettingsChanged: _updateSettings,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _running || load.records.isEmpty
                    ? null
                    : () => _runTuning(load.records),
                icon: _running
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_arrow),
                label: Text(
                  _running
                      ? 'Running $_processed/${load.records.length}'
                      : 'Run on Saved Recordings',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 20),
              _RunHistoryPanel(runs: load.runs),
            ],
          );
        },
      ),
    );
  }

  void _updateVersion(String value) {
    _updateSettings(_settings.copyWith(detectionVersion: value.trim()));
  }

  void _updatePreset(SensitivityPreset preset) {
    setState(() {
      _preset = preset;
      _settings = DetectionSettings.forPreset(
        preset,
        detectionVersion: _versionController.text.trim(),
      );
    });
  }

  void _updateSettings(DetectionSettings settings) {
    setState(() => _settings = settings);
  }

  Future<void> _runTuning(List<TestLogRecord> records) async {
    final version = _versionController.text.trim();
    if (version.isEmpty) {
      setState(() => _error = 'Enter a detection version for this tuning run.');
      return;
    }
    if (version == CaptureConstants.detectionEngineVersion) {
      setState(
        () => _error =
            'Tuning re-runs need a new detection version, not ${CaptureConstants.detectionEngineVersion}.',
      );
      return;
    }

    final repository = AppScope.of(context).captureRepository;
    final messenger = ScaffoldMessenger.of(context);
    final runSettings = _settings.copyWith(detectionVersion: version);
    setState(() {
      _running = true;
      _processed = 0;
      _error = null;
    });

    var created = 0;
    try {
      for (var index = 0; index < records.length; index++) {
        final record = records[index];
        final createdAt = DateTime.now();
        AutoDetectionResult autoResult;
        try {
          final waveform = await _reader.read(record.capture.wavFilePath);
          autoResult = _engine.detect(
            waveform: waveform,
            travelDistanceInches: record.input.travelDistanceInches,
            settings: runSettings,
          );
        } catch (error) {
          autoResult = AutoDetectionResult.failed(
            gradeReasons: ['wav_read_error', error.runtimeType.toString()],
          );
        }

        final manual = record.manualResult;
        final comparison = manual.speedMph == null
            ? const AutoManualComparisonResult.pending()
            : _comparison.compare(autoResult: autoResult, manualResult: manual);
        await repository.saveDetectionRun(
          DetectionRunRecord(
            schemaVersion: 1,
            runId: _runIdFor(record, createdAt, index),
            testId: record.testId,
            createdAt: createdAt,
            detectionEngineVersion: version,
            settings: runSettings,
            autoResult: autoResult,
            comparison: comparison,
          ),
        );
        created++;
        if (mounted) {
          setState(() => _processed = created);
        }
      }

      if (!mounted) {
        return;
      }
      setState(() {
        _loadFuture = _load();
      });
      unawaited(_loadFuture);
      messenger.showSnackBar(
        SnackBar(content: Text('Saved $created detection run results.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _running = false);
      }
    }
  }

  String _runIdFor(TestLogRecord record, DateTime createdAt, int index) {
    final timestamp = createdAt.toUtc().toIso8601String().replaceAll(
      RegExp('[^0-9]'),
      '',
    );
    final sequence = (index + 1).toString().padLeft(4, '0');
    return '${record.testId}-RUN-$timestamp-$sequence';
  }
}

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({
    required this.versionController,
    required this.preset,
    required this.settings,
    required this.onVersionChanged,
    required this.onPresetChanged,
    required this.onSettingsChanged,
  });

  final TextEditingController versionController;
  final SensitivityPreset preset;
  final DetectionSettings settings;
  final ValueChanged<String> onVersionChanged;
  final ValueChanged<SensitivityPreset> onPresetChanged;
  final ValueChanged<DetectionSettings> onSettingsChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Detection Settings',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: versionController,
              decoration: const InputDecoration(
                labelText: 'New Detection Version',
              ),
              onChanged: onVersionChanged,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<SensitivityPreset>(
              initialValue: preset,
              decoration: const InputDecoration(labelText: 'Preset Baseline'),
              items: SensitivityPreset.values
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text(value.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  onPresetChanged(value);
                }
              },
            ),
            const SizedBox(height: 10),
            _DoubleSlider(
              label: 'Threshold Multiplier',
              value: settings.thresholdMultiplier,
              min: 2,
              max: 12,
              divisions: 100,
              display: settings.thresholdMultiplier.toStringAsFixed(2),
              onChanged: (value) => onSettingsChanged(
                settings.copyWith(thresholdMultiplier: value),
              ),
            ),
            _DoubleSlider(
              label: 'Minimum Peak Amplitude',
              value: settings.minPeakAmplitude,
              min: 0.02,
              max: 0.30,
              divisions: 140,
              display: settings.minPeakAmplitude.toStringAsFixed(3),
              onChanged: (value) =>
                  onSettingsChanged(settings.copyWith(minPeakAmplitude: value)),
            ),
            _DoubleSlider(
              label: 'Minimum Peak Separation',
              value: settings.minPeakSeparationMs.toDouble(),
              min: 4,
              max: 60,
              divisions: 56,
              display: '${settings.minPeakSeparationMs} ms',
              onChanged: (value) => onSettingsChanged(
                settings.copyWith(minPeakSeparationMs: value.round()),
              ),
            ),
            _DoubleSlider(
              label: 'Sharpness Window',
              value: settings.sharpnessWindowMs.toDouble(),
              min: 2,
              max: 40,
              divisions: 38,
              display: '${settings.sharpnessWindowMs} ms',
              onChanged: (value) => onSettingsChanged(
                settings.copyWith(sharpnessWindowMs: value.round()),
              ),
            ),
            _DoubleSlider(
              label: 'Noise Percentile',
              value: settings.noisePercentile,
              min: 0.05,
              max: 0.75,
              divisions: 70,
              display: settings.noisePercentile.toStringAsFixed(2),
              onChanged: (value) =>
                  onSettingsChanged(settings.copyWith(noisePercentile: value)),
            ),
            const SizedBox(height: 6),
            Text('Speed Window', style: Theme.of(context).textTheme.labelLarge),
            RangeSlider(
              min: 1,
              max: 70,
              divisions: 69,
              labels: RangeLabels(
                settings.minSpeedMph.toStringAsFixed(0),
                settings.maxSpeedMph.toStringAsFixed(0),
              ),
              values: RangeValues(settings.minSpeedMph, settings.maxSpeedMph),
              onChanged: (values) => onSettingsChanged(
                settings.copyWith(
                  minSpeedMph: values.start,
                  maxSpeedMph: values.end,
                ),
              ),
            ),
            Text(
              '${settings.minSpeedMph.toStringAsFixed(0)}-${settings.maxSpeedMph.toStringAsFixed(0)} MPH',
            ),
          ],
        ),
      ),
    );
  }
}

class _DoubleSlider extends StatelessWidget {
  const _DoubleSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.display,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.labelLarge),
            ),
            Text(display),
          ],
        ),
        Slider(
          min: min,
          max: max,
          divisions: divisions,
          value: value.clamp(min, max),
          label: display,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _RunHistoryPanel extends StatelessWidget {
  const _RunHistoryPanel({required this.runs});

  final List<DetectionRunRecord> runs;

  @override
  Widget build(BuildContext context) {
    final recent = runs.take(25).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Run History', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (recent.isEmpty)
          const Text('No tuning re-runs yet')
        else
          ...recent.map(
            (run) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                title: Text('${run.testId} | ${run.detectionEngineVersion}'),
                subtitle: Text(
                  '${Formatters.compactDateTime.format(run.createdAt)} | '
                  '${run.settings.preset.label} | '
                  '${run.autoResult.engineSelfGrade?.label ?? 'Ungraded'} | '
                  '${run.autoResult.speedMph == null ? 'no speed' : Formatters.mph(run.autoResult.speedMph!)}',
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TuningLoad {
  const _TuningLoad({required this.records, required this.runs});

  final List<TestLogRecord> records;
  final List<DetectionRunRecord> runs;
}
