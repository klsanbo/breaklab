import '../../models/break_intent.dart';

/// In-memory field-protocol state for the current capture screen session.
class CaptureProtocol {
  CaptureProtocol({BreakIntent initialIntent = BreakIntent.medium})
    : _selectedIntent = initialIntent,
      _counts = {for (final intent in BreakIntent.values) intent: 0};

  BreakIntent _selectedIntent;
  int _nextBreakNumber = 1;
  final Map<BreakIntent, int> _counts;

  BreakIntent get selectedIntent => _selectedIntent;
  int get nextBreakNumber => _nextBreakNumber;

  Map<BreakIntent, int> get counts => {
    for (final intent in BreakIntent.values) intent: _counts[intent] ?? 0,
  };

  bool get isComplete =>
      BreakIntent.values.every((intent) => countFor(intent) >= 5);

  int countFor(BreakIntent intent) => _counts[intent] ?? 0;

  void select(BreakIntent intent) {
    _selectedIntent = intent;
  }

  ArmedCapture arm() {
    return ArmedCapture(breakNumber: _nextBreakNumber, intent: _selectedIntent);
  }

  void complete(ArmedCapture capture) {
    _counts[capture.intent] = countFor(capture.intent) + 1;
    _nextBreakNumber++;
  }
}

class ArmedCapture {
  const ArmedCapture({required this.breakNumber, required this.intent});

  final int breakNumber;
  final BreakIntent intent;
}
