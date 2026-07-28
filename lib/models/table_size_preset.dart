/// Standard table-size presets for center breaks from the head string.
enum TableSizePreset {
  bar7('7ft', '7ft Bar Box', 36.75),
  home8('8ft', '8ft Home', 41.75),
  pro8('pro8', '8ft Pro / Oversize', 43.75),
  regulation9('9ft', '9ft Regulation', 47.75),
  custom('custom', 'Custom', null);

  const TableSizePreset(this.code, this.label, this.travelDistanceInches);

  final String code;
  final String label;
  final double? travelDistanceInches;

  bool get requiresManualDistance => travelDistanceInches == null;

  static TableSizePreset fromCode(String? code) {
    return TableSizePreset.values.firstWhere(
      (preset) => preset.code == code,
      orElse: () => TableSizePreset.custom,
    );
  }
}
