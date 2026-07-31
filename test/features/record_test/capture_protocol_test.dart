import 'package:breaklab_tester/features/record_test/capture_protocol.dart';
import 'package:breaklab_tester/models/break_intent.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a recording carries the tag selected when it was armed', () {
    final protocol = CaptureProtocol();

    protocol.select(BreakIntent.hard);
    final armed = protocol.arm();
    protocol.select(BreakIntent.soft);
    protocol.complete(armed);

    expect(armed.intent, BreakIntent.hard);
    expect(protocol.countFor(BreakIntent.hard), 1);
    expect(protocol.countFor(BreakIntent.soft), 0);
  });

  test('the intent tag is sticky across captures', () {
    final protocol = CaptureProtocol();

    expect(protocol.selectedIntent, BreakIntent.medium);
    protocol.select(BreakIntent.soft);
    protocol.complete(protocol.arm());
    final second = protocol.arm();

    expect(protocol.selectedIntent, BreakIntent.soft);
    expect(second.intent, BreakIntent.soft);
  });

  test('the counter counts by tag within the current session only', () {
    final protocol = CaptureProtocol();

    protocol.select(BreakIntent.hard);
    protocol.complete(protocol.arm());
    protocol.complete(protocol.arm());
    protocol.select(BreakIntent.medium);
    protocol.complete(protocol.arm());

    expect(protocol.countFor(BreakIntent.hard), 2);
    expect(protocol.countFor(BreakIntent.medium), 1);
    expect(protocol.countFor(BreakIntent.soft), 0);

    final nextSession = CaptureProtocol();
    expect(nextSession.countFor(BreakIntent.hard), 0);
    expect(nextSession.countFor(BreakIntent.medium), 0);
    expect(nextSession.countFor(BreakIntent.soft), 0);
  });

  test('break numbers are sequential captures, not canceled arms', () {
    final protocol = CaptureProtocol();

    final canceled = protocol.arm();
    final firstSaved = protocol.arm();
    protocol.complete(firstSaved);
    final secondSaved = protocol.arm();

    expect(canceled.breakNumber, 1);
    expect(firstSaved.breakNumber, 1);
    expect(secondSaved.breakNumber, 2);
  });
}
