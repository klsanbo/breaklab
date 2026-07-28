import 'dart:io';

import 'package:crypto/crypto.dart';

/// Computes a digest for immutable originals saved by the tester.
class OriginalHashService {
  const OriginalHashService();

  Future<String> sha256ForFile(String filePath) async {
    final bytes = await File(filePath).readAsBytes();
    return sha256.convert(bytes).toString();
  }
}
