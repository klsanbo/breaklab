/// Generates Break Speed Tester IDs in the required BST-YYYYMMDD-#### format.
class TestIdGenerator {
  const TestIdGenerator();

  String build({required DateTime date, required int sequence}) {
    final datePart =
        '${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';
    final sequencePart = sequence.toString().padLeft(4, '0');
    return 'BST-$datePart-$sequencePart';
  }

  int? sequenceForDate({required String testId, required DateTime date}) {
    final datePart =
        '${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';
    final match = RegExp('^BST-$datePart-(\\d{4})\$').firstMatch(testId);
    if (match == null) {
      return null;
    }
    return int.tryParse(match.group(1)!);
  }
}
