import 'package:break_speed_tester/core/test_id_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('builds required BST date sequence IDs', () {
    const generator = TestIdGenerator();

    expect(
      generator.build(date: DateTime(2026, 7, 27), sequence: 12),
      'BST-20260727-0012',
    );
  });

  test('extracts sequence only for matching date', () {
    const generator = TestIdGenerator();

    expect(
      generator.sequenceForDate(
        testId: 'BST-20260727-0042',
        date: DateTime(2026, 7, 27),
      ),
      42,
    );
    expect(
      generator.sequenceForDate(
        testId: 'BST-20260726-0042',
        date: DateTime(2026, 7, 27),
      ),
      isNull,
    );
  });
}
