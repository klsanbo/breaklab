import 'package:flutter/material.dart';

import '../../core/formatters.dart';
import '../../models/detection_run_record.dart';
import '../../models/test_log_record.dart';
import '../../widgets/app_scope.dart';

class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key});

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  late Future<_CompareLoad> _loadFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadFuture = _load();
  }

  Future<_CompareLoad> _load() async {
    final repository = AppScope.of(context).captureRepository;
    final records = await repository.loadRecords();
    final runs = await repository.loadDetectionRuns();
    return _CompareLoad(records: records, runs: runs);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Compare Results')),
      body: FutureBuilder<_CompareLoad>(
        future: _loadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final load =
              snapshot.data ?? const _CompareLoad(records: [], runs: []);
          final records = load.records;
          final runs = load.runs;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SummaryPanel(records: records, runs: runs),
              const SizedBox(height: 16),
              Text('Records', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              if (records.isEmpty)
                const Center(child: Text('No test-log records yet'))
              else
                ...records.map(
                  (record) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ComparisonTile(
                      record: record,
                      tuningRuns: runs
                          .where((run) => run.testId == record.testId)
                          .toList(),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryPanel extends StatelessWidget {
  const _SummaryPanel({required this.records, required this.runs});

  final List<TestLogRecord> records;
  final List<DetectionRunRecord> runs;

  @override
  Widget build(BuildContext context) {
    final stats = <AccuracyGrade, _GradeStats>{
      for (final grade in AccuracyGrade.values) grade: _GradeStats(),
    };

    for (final record in records) {
      _addResult(stats, record.autoResult, record.comparison);
    }
    for (final run in runs) {
      _addResult(stats, run.autoResult, run.comparison);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Self-Grade Honesty',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            ...AccuracyGrade.values.map((grade) {
              final gradeStats = stats[grade]!;
              final honesty = gradeStats.judged == 0
                  ? 'n/a'
                  : '${gradeStats.honest}/${gradeStats.judged}';
              return _Line(
                label: grade.label,
                value:
                    'outputs ${gradeStats.count} | judged ${gradeStats.judged} | honest $honesty',
              );
            }),
          ],
        ),
      ),
    );
  }

  void _addResult(
    Map<AccuracyGrade, _GradeStats> stats,
    AutoDetectionResult autoResult,
    AutoManualComparisonResult comparison,
  ) {
    final grade = autoResult.engineSelfGrade;
    if (grade == null) {
      return;
    }
    final gradeStats = stats[grade]!;
    gradeStats.count++;
    if (comparison.actualDiffWithinSelfGradeClaim != null) {
      gradeStats.judged++;
      if (comparison.actualDiffWithinSelfGradeClaim == true) {
        gradeStats.honest++;
      }
    }
  }
}

class _ComparisonTile extends StatelessWidget {
  const _ComparisonTile({required this.record, required this.tuningRuns});

  final TestLogRecord record;
  final List<DetectionRunRecord> tuningRuns;

  @override
  Widget build(BuildContext context) {
    final auto = record.autoResult;
    final manual = record.manualResult;
    final comparison = record.comparison;
    return ListTile(
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      title: Row(
        children: [
          Expanded(child: Text(record.testId)),
          Text(
            _autoMphLabel(auto),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _inline(
            'Auto',
            auto.speedMph == null
                ? 'not run'
                : '${Formatters.milliseconds(auto.gapMs ?? 0)} | '
                      '${auto.engineSelfGrade?.label ?? 'Ungraded'}',
          ),
          _inline(
            'Manual',
            manual.speedMph == null
                ? 'not reviewed'
                : '${Formatters.mph(manual.speedMph!)} | '
                      '${Formatters.milliseconds(manual.gapMs ?? 0)}',
          ),
          _inline(
            'Diff',
            comparison.mphDiffSigned == null
                ? 'pending'
                : 'signed ${comparison.mphDiffSigned!.toStringAsFixed(2)} MPH | '
                      'abs ${comparison.mphDiffAbsolute!.toStringAsFixed(2)} MPH | '
                      'gap ${comparison.gapDiffMs!.toStringAsFixed(3)} ms | '
                      'honest ${comparison.actualDiffWithinSelfGradeClaim == true ? 'yes' : 'no'}',
          ),
          if (tuningRuns.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Tuning Runs', style: Theme.of(context).textTheme.labelLarge),
            ...tuningRuns.map(_tuningRunLine),
          ],
        ],
      ),
      isThreeLine: true,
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

  Widget _tuningRunLine(DetectionRunRecord run) {
    final auto = run.autoResult;
    final comparison = run.comparison;
    final speed = auto.speedMph == null
        ? 'no speed'
        : Formatters.mph(auto.speedMph!);
    final diff = comparison.mphDiffSigned == null
        ? 'diff pending'
        : 'diff ${comparison.mphDiffSigned!.toStringAsFixed(2)} MPH | honest ${comparison.actualDiffWithinSelfGradeClaim == true ? 'yes' : 'no'}';
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        '${run.detectionEngineVersion} ${run.settings.preset.label}: '
        '$speed | ${auto.engineSelfGrade?.label ?? 'Ungraded'} | $diff',
      ),
    );
  }

  Widget _inline(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text('$label: $value'),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: Theme.of(context).textTheme.labelLarge),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class _GradeStats {
  int count = 0;
  int judged = 0;
  int honest = 0;
}

class _CompareLoad {
  const _CompareLoad({required this.records, required this.runs});

  final List<TestLogRecord> records;
  final List<DetectionRunRecord> runs;
}
