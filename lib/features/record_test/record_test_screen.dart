import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/capture_constants.dart';
import '../../core/formatters.dart';
import '../../models/break_intent.dart';
import '../../models/detection_settings.dart';
import '../../models/sensitivity_preset.dart';
import '../../models/table_size_preset.dart';
import '../../models/test_log_record.dart';
import '../../services/audio/original_hash_service.dart';
import '../../services/audio/pcm_wav_recorder.dart';
import '../../services/audio/wav_inspector.dart';
import '../../services/audio/wav_pcm_reader.dart';
import '../../services/detection/breaklab_detection_engine.dart';
import '../../services/detection/comparison_service.dart';
import '../../services/device/device_snapshot_service.dart';
import '../../services/storage/test_bundle_exporter.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/level_meter.dart';
import '../compare/compare_screen.dart';
import '../preset_tuning/preset_tuning_screen.dart';
import '../waveform_review/waveform_review_screen.dart';
import 'capture_protocol.dart';

class RecordTestScreen extends StatefulWidget {
  const RecordTestScreen({super.key});

  @override
  State<RecordTestScreen> createState() => _RecordTestScreenState();
}

class _RecordTestScreenState extends State<RecordTestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _distanceController = TextEditingController(text: '36.75');
  final _recorder = PcmWavRecorder();
  final _wavInspector = const WavInspector();
  final _hashService = const OriginalHashService();
  final _deviceService = DeviceSnapshotService();
  final _bundleExporter = const TestBundleExporter();
  final _wavReader = const WavPcmReader();
  final _detectionEngine = const BreakLabDetectionEngine();
  final _comparisonService = const ComparisonService();
  final _protocol = CaptureProtocol();

  Future<List<TestLogRecord>> _recordsFuture = Future.value(const []);
  Timer? _timer;
  DateTime? _startedAt;
  Duration _elapsed = Duration.zero;
  TableSizePreset _tableSizePreset = TableSizePreset.bar7;
  SensitivityPreset _preset = SensitivityPreset.normal;
  bool _wavSupported = false;
  bool _recording = false;
  bool _busy = true;
  bool _exporting = false;
  String? _activeTestId;
  ArmedCapture? _activeCapture;
  String? _processingTestId;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recordsFuture = AppScope.of(context).captureRepository.loadRecords();
      unawaited(_checkRecorder());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _distanceController.dispose();
    unawaited(_recorder.dispose());
    super.dispose();
  }

  Future<void> _checkRecorder() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final supported = await _recorder.supportsRequiredPcmWav();
      if (!mounted) {
        return;
      }
      setState(() {
        _wavSupported = supported;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _reloadRecords() async {
    setState(() {
      _recordsFuture = AppScope.of(context).captureRepository.loadRecords();
    });
    await _recordsFuture;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('BreakLab Tester')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _ContractPanel(wavSupported: _wavSupported),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: _fieldWidth(context),
                  child: DropdownButtonFormField<TableSizePreset>(
                    initialValue: _tableSizePreset,
                    decoration: const InputDecoration(labelText: 'Table Size'),
                    items: TableSizePreset.values
                        .map(
                          (preset) => DropdownMenuItem(
                            value: preset,
                            child: Text(preset.label),
                          ),
                        )
                        .toList(),
                    onChanged: _recording
                        ? null
                        : (preset) {
                            if (preset != null) {
                              _selectTableSize(preset);
                            }
                          },
                  ),
                ),
                if (_tableSizePreset.requiresManualDistance)
                  SizedBox(
                    width: _fieldWidth(context),
                    child: TextFormField(
                      controller: _distanceController,
                      decoration: const InputDecoration(
                        labelText: 'Custom Travel Distance',
                        suffixText: 'in',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      enabled: !_recording,
                      validator: _positiveNumber,
                    ),
                  )
                else
                  SizedBox(
                    width: _fieldWidth(context),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Resolved Travel Distance',
                      ),
                      child: Text(
                        Formatters.inches(_resolvedTravelDistanceInches),
                      ),
                    ),
                  ),
                SizedBox(
                  width: _fieldWidth(context),
                  child: DropdownButtonFormField<SensitivityPreset>(
                    initialValue: _preset,
                    decoration: const InputDecoration(
                      labelText: 'Sensitivity Preset',
                    ),
                    items: SensitivityPreset.values
                        .map(
                          (preset) => DropdownMenuItem(
                            value: preset,
                            child: Text(preset.label),
                          ),
                        )
                        .toList(),
                    onChanged: _recording
                        ? null
                        : (preset) {
                            if (preset != null) {
                              setState(() => _preset = preset);
                            }
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _IntentProtocolPanel(
              selectedIntent: _protocol.selectedIntent,
              activeIntent: _activeCapture?.intent,
              nextBreakNumber:
                  _activeCapture?.breakNumber ?? _protocol.nextBreakNumber,
              counts: _protocol.counts,
              complete: _protocol.isComplete,
              enabled: !_recording && !_busy,
              onIntentChanged: (intent) {
                setState(() => _protocol.select(intent));
              },
            ),
            const SizedBox(height: 16),
            _RecordingPanel(
              recording: _recording,
              elapsed: _elapsed,
              activeTestId: _activeTestId,
              activeCapture: _activeCapture,
              nextBreakNumber: _protocol.nextBreakNumber,
              recorder: _recorder,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _canStart ? _startRecording : null,
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.fiber_manual_record),
              label: const Text('Start PCM WAV Recording'),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: _recording && !_busy ? _stopAndSave : null,
              icon: const Icon(Icons.stop),
              label: const Text('Stop and Save Original'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _recording && !_busy ? _cancelRecording : null,
              icon: const Icon(Icons.close),
              label: const Text('Cancel Recording'),
            ),
            const SizedBox(height: 24),
            Text('Test Log', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _recording || _exporting ? null : _exportBundle,
              icon: _exporting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.ios_share),
              label: const Text('Export Test Bundle'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _recording
                  ? null
                  : () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const CompareScreen(),
                        ),
                      );
                    },
              icon: const Icon(Icons.compare_arrows),
              label: const Text('Compare Results'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _recording
                  ? null
                  : () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PresetTuningScreen(),
                        ),
                      );
                    },
              icon: const Icon(Icons.tune),
              label: const Text('Preset Tuning'),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<TestLogRecord>>(
              future: _recordsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final records = snapshot.data ?? const [];
                if (records.isEmpty) {
                  return const _EmptyLedger();
                }
                return Column(
                  children: records
                      .map(
                        (record) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _TestLogTile(
                            record: record,
                            onChanged: _reloadRecords,
                            processing: _processingTestId == record.testId,
                            onRunDetection: () => _runDetection(record),
                            onComparisonMphSaved: (value) =>
                                _saveComparisonMph(record, value),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  bool get _canStart {
    return !_busy && !_recording && _wavSupported;
  }

  double _fieldWidth(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width - 32;
    return width > 720 ? (width - 12) / 2 : width;
  }

  String? _positiveNumber(String? value) {
    final parsed = double.tryParse(value ?? '');
    if (parsed == null || parsed <= 0) {
      return 'Enter a positive distance';
    }
    return null;
  }

  double get _resolvedTravelDistanceInches {
    return _tableSizePreset.travelDistanceInches ??
        double.tryParse(_distanceController.text.trim()) ??
        0;
  }

  void _selectTableSize(TableSizePreset preset) {
    setState(() {
      _tableSizePreset = preset;
      final presetDistance = preset.travelDistanceInches;
      if (presetDistance != null) {
        _distanceController.text = presetDistance.toStringAsFixed(2);
      }
    });
  }

  Future<void> _startRecording() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final repository = AppScope.of(context).captureRepository;
    final armedCapture = _protocol.arm();
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final testId = await repository.nextTestId();
      final path = await repository.createOriginalPath(testId);
      await _recorder.start(path);
      _startedAt = DateTime.now();
      _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        final startedAt = _startedAt;
        if (startedAt != null && mounted) {
          setState(() => _elapsed = DateTime.now().difference(startedAt));
        }
      });
      if (!mounted) {
        return;
      }
      setState(() {
        _activeTestId = testId;
        _activeCapture = armedCapture;
        _recording = true;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _stopAndSave() async {
    final testId = _activeTestId;
    final activeCapture = _activeCapture;
    if (testId == null || activeCapture == null) {
      return;
    }
    final repository = AppScope.of(context).captureRepository;

    setState(() {
      _busy = true;
      _error = null;
    });
    _timer?.cancel();

    try {
      final stoppedPath = await _recorder.stop();
      final wavInfo = await _wavInspector.inspectFile(stoppedPath);
      final sha256 = await _hashService.sha256ForFile(stoppedPath);
      final device = await _deviceService.readCurrentDevice();
      final record = TestLogRecord.fromWav(
        testId: testId,
        breakNumber: activeCapture.breakNumber,
        recordedAt: DateTime.now(),
        intent: activeCapture.intent,
        sensitivityPreset: _preset.label,
        tableSizePreset: _tableSizePreset.code,
        travelDistanceInches: _resolvedTravelDistanceInches,
        device: device,
        wavInfo: wavInfo,
        sha256: sha256,
      );
      await repository.saveRecord(record);
      _protocol.complete(activeCapture);

      if (!mounted) {
        return;
      }
      setState(() {
        _activeTestId = null;
        _activeCapture = null;
        _recording = false;
        _elapsed = Duration.zero;
        _startedAt = null;
      });
      await _reloadRecords();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _cancelRecording() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    _timer?.cancel();

    try {
      await _recorder.cancelAndDeleteActiveFile();
      if (!mounted) {
        return;
      }
      setState(() {
        _activeTestId = null;
        _activeCapture = null;
        _recording = false;
        _elapsed = Duration.zero;
        _startedAt = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _exportBundle() async {
    final repository = AppScope.of(context).captureRepository;
    setState(() {
      _exporting = true;
      _error = null;
    });
    try {
      final bundle = await _bundleExporter.exportBundle(repository);
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(bundle.path)],
          subject: 'BreakLab Tester bundle',
          text: 'BreakLab Tester ledger and original WAV files.',
        ),
      );
      if (!mounted) {
        return;
      }
      final resultLabel = switch (result.status) {
        ShareResultStatus.success => 'shared',
        ShareResultStatus.dismissed => 'created',
        ShareResultStatus.unavailable => 'created',
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bundle $resultLabel: ${bundle.path}')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  Future<void> _runDetection(TestLogRecord record) async {
    final repository = AppScope.of(context).captureRepository;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _processingTestId = record.testId;
      _error = null;
    });

    try {
      final waveform = await _wavReader.read(record.capture.wavFilePath);
      final settings = DetectionSettings.forPreset(
        SensitivityPreset.fromLabel(record.input.sensitivityPreset),
        detectionVersion: record.detectionEngineVersion,
      );
      final autoResult = _detectionEngine.detect(
        waveform: waveform,
        travelDistanceInches: record.input.travelDistanceInches,
        settings: settings,
      );
      final manual = record.manualResult;
      final hasManual = manual.speedMph != null;
      final updated = record.copyWith(
        autoResult: autoResult,
        comparison: hasManual
            ? _comparisonService.compare(
                autoResult: autoResult,
                manualResult: manual,
                comparisonMph: record.comparison.comparisonMph,
              )
            : record.comparison,
      );
      await repository.saveRecord(updated);
      if (!mounted) {
        return;
      }
      await _reloadRecords();
      final grade = autoResult.engineSelfGrade?.label ?? 'Pending';
      messenger.showSnackBar(
        SnackBar(content: Text('${record.testId} detection saved: $grade')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _processingTestId = null);
      }
    }
  }

  Future<void> _saveComparisonMph(
    TestLogRecord record,
    double? comparisonMph,
  ) async {
    final repository = AppScope.of(context).captureRepository;
    final latest = await repository.findRecord(record.testId) ?? record;
    final updated = latest.copyWith(
      comparison: latest.comparison.withComparisonMph(comparisonMph),
    );
    await repository.saveRecord(updated);
    if (mounted) {
      await _reloadRecords();
    }
  }
}

class _ContractPanel extends StatelessWidget {
  const _ContractPanel({required this.wavSupported});

  final bool wavSupported;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Capture Contract',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            _ContractLine(
              label: 'Format',
              value: CaptureConstants.audioEncoding,
              ok: true,
            ),
            _ContractLine(
              label: 'Sample Rate',
              value: '${CaptureConstants.sampleRateHz} Hz',
              ok: true,
            ),
            _ContractLine(
              label: 'Channels',
              value: '${CaptureConstants.channelCount} mono',
              ok: true,
            ),
            _ContractLine(
              label: 'WAV Encoder',
              value: wavSupported ? 'Supported' : 'Unavailable',
              ok: wavSupported,
            ),
          ],
        ),
      ),
    );
  }
}

class _ContractLine extends StatelessWidget {
  const _ContractLine({
    required this.label,
    required this.value,
    required this.ok,
  });

  final String label;
  final String value;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle : Icons.error,
            size: 18,
            color: ok
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.error,
          ),
          const SizedBox(width: 8),
          SizedBox(width: 112, child: Text(label)),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.titleSmall),
          ),
        ],
      ),
    );
  }
}

class _IntentProtocolPanel extends StatelessWidget {
  const _IntentProtocolPanel({
    required this.selectedIntent,
    required this.activeIntent,
    required this.nextBreakNumber,
    required this.counts,
    required this.complete,
    required this.enabled,
    required this.onIntentChanged,
  });

  final BreakIntent selectedIntent;
  final BreakIntent? activeIntent;
  final int nextBreakNumber;
  final Map<BreakIntent, int> counts;
  final bool complete;
  final bool enabled;
  final ValueChanged<BreakIntent> onIntentChanged;

  @override
  Widget build(BuildContext context) {
    final visibleIntent = activeIntent ?? selectedIntent;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Break #$nextBreakNumber',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text('Next tag: ${visibleIntent.label}'),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<BreakIntent>(
              showSelectedIcon: false,
              segments: BreakIntent.values
                  .map(
                    (intent) => ButtonSegment<BreakIntent>(
                      value: intent,
                      label: Text(intent.label),
                    ),
                  )
                  .toList(),
              selected: {visibleIntent},
              onSelectionChanged: enabled
                  ? (selection) => onIntentChanged(selection.first)
                  : null,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: BreakIntent.values
                  .map(
                    (intent) => _ProtocolBucket(
                      intent: intent,
                      count: counts[intent] ?? 0,
                    ),
                  )
                  .toList(),
            ),
            if (complete) ...[
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Text(
                    'FIELD PROTOCOL COMPLETE',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProtocolBucket extends StatelessWidget {
  const _ProtocolBucket({required this.intent, required this.count});

  final BreakIntent intent;
  final int count;

  @override
  Widget build(BuildContext context) {
    final complete = count >= 5;
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: complete ? colorScheme.primaryContainer : colorScheme.surface,
        border: Border.all(
          color: complete ? colorScheme.primary : colorScheme.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (complete) ...[
              Icon(Icons.check_circle, size: 16, color: colorScheme.primary),
              const SizedBox(width: 5),
            ],
            Text('${intent.label} $count/5'),
          ],
        ),
      ),
    );
  }
}

class _RecordingPanel extends StatelessWidget {
  const _RecordingPanel({
    required this.recording,
    required this.elapsed,
    required this.activeTestId,
    required this.activeCapture,
    required this.nextBreakNumber,
    required this.recorder,
  });

  final bool recording;
  final Duration elapsed;
  final String? activeTestId;
  final ArmedCapture? activeCapture;
  final int nextBreakNumber;
  final PcmWavRecorder recorder;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    activeTestId ?? 'Ready for break #$nextBreakNumber',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  recording
                      ? 'Recording #${activeCapture?.breakNumber ?? nextBreakNumber} '
                            '${activeCapture?.intent.label ?? ''}'
                      : 'Idle',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                Formatters.timer(elapsed),
                style: Theme.of(context).textTheme.displaySmall,
              ),
            ),
            const SizedBox(height: 16),
            StreamBuilder<MicLevel>(
              stream: recorder.levels,
              initialData: MicLevel.silent(),
              builder: (context, snapshot) {
                return LevelMeter(level: snapshot.data ?? MicLevel.silent());
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TestLogTile extends StatelessWidget {
  const _TestLogTile({
    required this.record,
    required this.onChanged,
    required this.processing,
    required this.onRunDetection,
    required this.onComparisonMphSaved,
  });

  final TestLogRecord record;
  final VoidCallback onChanged;
  final bool processing;
  final VoidCallback onRunDetection;
  final Future<void> Function(double? value) onComparisonMphSaved;

  @override
  Widget build(BuildContext context) {
    final hashPrefix = record.capture.sha256.length >= 12
        ? record.capture.sha256.substring(0, 12)
        : record.capture.sha256;
    final auto = record.autoResult;
    final manual = record.manualResult;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2, right: 10),
                  child: Icon(Icons.audio_file),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.testId,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${Formatters.compactDateTime.format(record.recordedAt)} | '
                        '${_breakNumberLabel(record.breakNumber)} | '
                        '${_intentLabel(record.input.intent)} | '
                        '${_tableLabel(record.input.tableSizePreset)} | '
                        '${Formatters.inches(record.input.travelDistanceInches)}',
                      ),
                      Text(
                        '${record.capture.durationMs} ms | '
                        '${record.capture.audioEncoding}, '
                        '${record.capture.sampleRateHz} Hz, '
                        '${record.capture.channels} ch, sha256 $hashPrefix',
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _autoMphLabel(auto),
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(_autoStatusLabel(auto)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(_manualStatusLabel(manual, record.comparison)),
            const SizedBox(height: 8),
            _ComparisonMphField(
              value: record.comparison.comparisonMph,
              onSave: onComparisonMphSaved,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'Run detection',
                  onPressed: processing ? null : onRunDetection,
                  icon: processing
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome),
                ),
                IconButton(
                  tooltip: 'Review waveform',
                  onPressed: () async {
                    final changed = await Navigator.of(context).push<bool>(
                      MaterialPageRoute<bool>(
                        builder: (_) =>
                            WaveformReviewScreen(testId: record.testId),
                      ),
                    );
                    if (changed == true) {
                      onChanged();
                    }
                  },
                  icon: const Icon(Icons.waves),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _autoMphLabel(AutoDetectionResult auto) {
    if (auto.detectedPairValid != true ||
        auto.engineSelfGrade == AccuracyGrade.unreliable ||
        auto.speedMph == null) {
      return '—';
    }
    return Formatters.mph(auto.speedMph!);
  }

  String _autoStatusLabel(AutoDetectionResult auto) {
    final grade = auto.engineSelfGrade;
    if (grade == null) {
      return 'Auto not run';
    }
    if (grade == AccuracyGrade.unreliable || auto.detectedPairValid == false) {
      return 'Unreliable';
    }
    final gap = auto.gapMs == null
        ? 'gap pending'
        : Formatters.milliseconds(auto.gapMs!);
    return '${grade.label} | $gap';
  }

  String _manualStatusLabel(
    ManualReviewResult manual,
    AutoManualComparisonResult comparison,
  ) {
    final manualMph = manual.speedMph;
    if (manualMph == null) {
      return 'Manual: not reviewed';
    }
    final diff = comparison.mphDiffSigned;
    final diffLabel = diff == null
        ? 'diff pending'
        : 'diff ${_signedMph(diff)}';
    return 'Manual: ${Formatters.mph(manualMph)} | $diffLabel';
  }

  String _signedMph(double value) {
    final prefix = value > 0 ? '+' : '';
    return '$prefix${value.toStringAsFixed(2)} MPH';
  }

  String _tableLabel(String? tableSizePreset) {
    if (tableSizePreset == null) {
      return 'Legacy';
    }
    return TableSizePreset.fromCode(tableSizePreset).label;
  }

  String _breakNumberLabel(int? breakNumber) {
    return breakNumber == null ? 'Break legacy' : 'Break #$breakNumber';
  }

  String _intentLabel(BreakIntent? intent) {
    return intent == null ? 'Intent legacy' : intent.label;
  }
}

class _ComparisonMphField extends StatefulWidget {
  const _ComparisonMphField({required this.value, required this.onSave});

  final double? value;
  final Future<void> Function(double? value) onSave;

  @override
  State<_ComparisonMphField> createState() => _ComparisonMphFieldState();
}

class _ComparisonMphFieldState extends State<_ComparisonMphField> {
  late final TextEditingController _controller;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _formatValue(widget.value));
  }

  @override
  void didUpdateWidget(covariant _ComparisonMphField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _controller.text = _formatValue(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            enabled: !_saving,
            decoration: InputDecoration(
              labelText: 'Break Speed MPH',
              suffixText: 'MPH',
              errorText: _error,
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save),
          label: const Text('Save'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final raw = _controller.text.trim();
    final parsed = raw.isEmpty ? null : double.tryParse(raw);
    if (raw.isNotEmpty && parsed == null) {
      setState(() => _error = 'Enter a number or leave blank');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(parsed);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  String _formatValue(double? value) {
    if (value == null) {
      return '';
    }
    return value.toStringAsFixed(1);
  }
}

class _EmptyLedger extends StatelessWidget {
  const _EmptyLedger();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No test-log records yet')),
      ),
    );
  }
}
