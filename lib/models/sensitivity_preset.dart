/// Sensitivity presets passed to the future detection engine.
enum SensitivityPreset {
  conservative('Conservative'),
  normal('Normal'),
  aggressive('Aggressive');

  const SensitivityPreset(this.label);

  final String label;

  static SensitivityPreset fromLabel(String? label) {
    return SensitivityPreset.values.firstWhere(
      (preset) => preset.label == label,
      orElse: () => SensitivityPreset.normal,
    );
  }
}
