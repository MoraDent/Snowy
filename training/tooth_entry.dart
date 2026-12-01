enum ChartKind {
  existing('Existing finding', 'حالة قائمة'),
  planned('Planned treatment', 'علاج مخطط'),
  performed('Performed treatment', 'إجراء منفذ');

  const ChartKind(this.english, this.arabic);
  final String english, arabic;
}

class ToothEntry {
  const ToothEntry(this.tooth, this.surface, this.kind, this.description);
  final int tooth;
  final String surface, description;
  final ChartKind kind;
  static List<String> surfaces(int tooth) => [
    'whole',
    'M',
    'D',
    'B',
    'L',
    tooth % 10 <= 3 ? 'I' : 'O',
  ];
  Map<String, Object> encode() {
    final quadrant = tooth ~/ 10, position = tooth % 10;
    if (quadrant < 1 ||
        quadrant > 8 ||
        position < 1 ||
        position > (quadrant <= 4 ? 8 : 5) ||
        !surfaces(tooth).contains(surface) ||
        description.trim().isEmpty ||
        description.length > 500)
      throw const FormatException('Invalid dental finding');
    return {
      'tooth': tooth,
      'surface': surface,
      'kind': kind.name,
      'description': description.trim(),
    };
  }

  factory ToothEntry.decode(Map<String, dynamic> data) => ToothEntry(
    data['tooth'] as int,
    data['surface'] as String,
    ChartKind.values.byName(data['kind'] as String),
    data['description'] as String,
  );
}
