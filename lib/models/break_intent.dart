/// Operator intent tag captured with each break recording.
enum BreakIntent {
  hard('hard', 'HARD'),
  medium('medium', 'MEDIUM'),
  soft('soft', 'SOFT');

  const BreakIntent(this.code, this.label);

  final String code;
  final String label;

  static BreakIntent? fromCodeOrNull(String? code) {
    for (final intent in BreakIntent.values) {
      if (intent.code == code) {
        return intent;
      }
    }
    return null;
  }

  static BreakIntent fromCode(String? code) {
    return fromCodeOrNull(code) ?? BreakIntent.medium;
  }
}
