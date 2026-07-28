import 'dart:io';

import 'package:archive/archive.dart';

import 'capture_repository.dart';

/// Creates a ZIP containing the schema-v1 ledger and every immutable WAV.
class TestBundleExporter {
  const TestBundleExporter();

  Future<File> exportBundle(CaptureRepository repository) async {
    final records = await repository.loadRecords();
    final archive = Archive();
    archive.addFile(
      ArchiveFile.string(
        'test-ledger-schema-v1.json',
        repository.encodeLedger(records),
      ),
    );
    final detectionRuns = await repository.loadDetectionRuns();
    archive.addFile(
      ArchiveFile.string(
        'detection-runs-schema-v1.json',
        repository.encodeDetectionRuns(detectionRuns),
      ),
    );

    for (final record in records) {
      final wavFile = File(record.capture.wavFilePath);
      if (!await wavFile.exists()) {
        continue;
      }
      final bytes = await wavFile.readAsBytes();
      archive.addFile(
        ArchiveFile.noCompress(
          'originals/${record.testId}.wav',
          bytes.length,
          bytes,
        ),
      );
    }

    final encoded = ZipEncoder().encodeBytes(archive);
    final exportPath = await repository.nextExportPath();
    final exportFile = File(exportPath);
    if (!await exportFile.parent.exists()) {
      await exportFile.parent.create(recursive: true);
    }
    await exportFile.writeAsBytes(encoded, flush: true);
    return exportFile;
  }
}
