import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../core/capture_constants.dart';
import '../../core/test_id_generator.dart';
import '../../models/detection_run_record.dart';
import '../../models/test_log_record.dart';

/// Local storage for immutable originals and the schema-v1 test ledger.
class CaptureRepository {
  final _testIdGenerator = const TestIdGenerator();

  Directory? _rootDirectory;
  File? _ledgerFile;
  File? _detectionRunsFile;

  Future<void> initialize() async {
    final documents = await getApplicationDocumentsDirectory();
    _rootDirectory = Directory(
      '${documents.path}${Platform.pathSeparator}break-speed-tester',
    );
    if (!await _rootDirectory!.exists()) {
      await _rootDirectory!.create(recursive: true);
    }

    final originals = await originalsDirectory();
    if (!await originals.exists()) {
      await originals.create(recursive: true);
    }

    _ledgerFile = File(
      '${_rootDirectory!.path}${Platform.pathSeparator}test-ledger-schema-v1.json',
    );
    final legacyLedgerFile = File(
      '${_rootDirectory!.path}${Platform.pathSeparator}capture-ledger.json',
    );
    if (!await _ledgerFile!.exists() && await legacyLedgerFile.exists()) {
      await legacyLedgerFile.copy(_ledgerFile!.path);
    }
    if (!await _ledgerFile!.exists()) {
      await _ledgerFile!.writeAsString(encodeLedger(const []));
    }

    _detectionRunsFile = File(
      '${_rootDirectory!.path}${Platform.pathSeparator}detection-runs-schema-v1.json',
    );
    if (!await _detectionRunsFile!.exists()) {
      await _detectionRunsFile!.writeAsString(encodeDetectionRuns(const []));
    }
  }

  Future<Directory> originalsDirectory() async {
    final root = _rootDirectory;
    if (root == null) {
      final documents = await getApplicationDocumentsDirectory();
      return Directory(
        '${documents.path}${Platform.pathSeparator}break-speed-tester${Platform.pathSeparator}originals',
      );
    }
    return Directory('${root.path}${Platform.pathSeparator}originals');
  }

  Future<Directory> exportsDirectory() async {
    await _ensureInitialized();
    final directory = Directory(
      '${_rootDirectory!.path}${Platform.pathSeparator}exports',
    );
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<File> ledgerFile() async {
    await _ensureInitialized();
    return _ledgerFile!;
  }

  Future<File> detectionRunsFile() async {
    await _ensureInitialized();
    return _detectionRunsFile!;
  }

  Future<List<TestLogRecord>> loadRecords() async {
    await _ensureInitialized();
    final raw = await _ledgerFile!.readAsString();
    if (raw.trim().isEmpty) {
      return [];
    }
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final captures =
        decoded['records'] as List? ?? decoded['captures'] as List? ?? const [];
    return captures
        .map(
          (capture) =>
              TestLogRecord.fromJson((capture as Map).cast<String, dynamic>()),
        )
        .toList()
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
  }

  Future<TestLogRecord?> findRecord(String testId) async {
    final records = await loadRecords();
    for (final record in records) {
      if (record.testId == testId) {
        return record;
      }
    }
    return null;
  }

  Future<String> nextTestId({DateTime? now}) async {
    final date = now ?? DateTime.now();
    final captures = await loadRecords();
    var maxSequence = 0;
    for (final capture in captures) {
      final sequence = _testIdGenerator.sequenceForDate(
        testId: capture.testId,
        date: date,
      );
      if (sequence != null && sequence > maxSequence) {
        maxSequence = sequence;
      }
    }
    return _testIdGenerator.build(date: date, sequence: maxSequence + 1);
  }

  Future<String> createOriginalPath(String testId) async {
    await _ensureInitialized();
    final originals = await originalsDirectory();
    if (!await originals.exists()) {
      await originals.create(recursive: true);
    }
    return '${originals.path}${Platform.pathSeparator}$testId.wav';
  }

  Future<void> saveRecord(TestLogRecord record) async {
    await _ensureInitialized();
    final captures = await loadRecords();
    final existingIndex = captures.indexWhere(
      (saved) => saved.testId == record.testId,
    );
    if (existingIndex >= 0) {
      captures[existingIndex] = record;
    } else {
      captures.add(record);
    }
    captures.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

    await _ledgerFile!.writeAsString(encodeLedger(captures));
  }

  Future<List<DetectionRunRecord>> loadDetectionRuns() async {
    await _ensureInitialized();
    final raw = await _detectionRunsFile!.readAsString();
    if (raw.trim().isEmpty) {
      return [];
    }
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final runs = decoded['runs'] as List? ?? const [];
    return runs
        .map(
          (run) =>
              DetectionRunRecord.fromJson((run as Map).cast<String, dynamic>()),
        )
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<List<DetectionRunRecord>> loadDetectionRunsForTest(
    String testId,
  ) async {
    final runs = await loadDetectionRuns();
    return runs.where((run) => run.testId == testId).toList();
  }

  Future<void> saveDetectionRun(DetectionRunRecord run) async {
    await _ensureInitialized();
    final runs = await loadDetectionRuns();
    if (runs.any((existing) => existing.runId == run.runId)) {
      throw StateError('Detection run already exists: ${run.runId}');
    }
    runs.add(run);
    runs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    await _detectionRunsFile!.writeAsString(encodeDetectionRuns(runs));
  }

  String encodeLedger(List<TestLogRecord> records) {
    return const JsonEncoder.withIndent('  ').convert({
      'schemaVersion': CaptureConstants.captureSchemaVersion,
      'records': records.map((record) => record.toJson()).toList(),
    });
  }

  String encodeDetectionRuns(List<DetectionRunRecord> runs) {
    return const JsonEncoder.withIndent('  ').convert({
      'schemaVersion': 1,
      'runs': runs.map((run) => run.toJson()).toList(),
    });
  }

  Future<String> nextExportPath() async {
    final exports = await exportsDirectory();
    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '')
        .replaceAll('.', '-');
    return '${exports.path}${Platform.pathSeparator}break-speed-tester-bundle-$timestamp.zip';
  }

  Future<void> _ensureInitialized() async {
    if (_ledgerFile == null) {
      await initialize();
    }
  }
}
