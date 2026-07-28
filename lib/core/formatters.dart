import 'package:intl/intl.dart';

/// Common display formatting for capture screens.
class Formatters {
  Formatters._();

  static final DateFormat compactDateTime = DateFormat('MMM d, yyyy h:mm a');

  static String timer(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    final milliseconds = duration.inMilliseconds
        .remainder(1000)
        .toString()
        .padLeft(3, '0');
    return '$minutes:$seconds.$milliseconds';
  }

  static String inches(double value) {
    return '${value.toStringAsFixed(2)} in';
  }

  static String milliseconds(double value) {
    return '${value.toStringAsFixed(3)} ms';
  }

  static String mph(double value) {
    return '${value.toStringAsFixed(2)} MPH';
  }
}
