/// Operator-level settings stored alongside normalized collections.
class AppSettings {
  const AppSettings({
    this.operationalExpenses = 0.0,
    this.seeded = false,
  });

  final double operationalExpenses;
  final bool seeded;

  AppSettings copyWith({
    double? operationalExpenses,
    bool? seeded,
  }) {
    return AppSettings(
      operationalExpenses: operationalExpenses ?? this.operationalExpenses,
      seeded: seeded ?? this.seeded,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'operationalExpenses': operationalExpenses,
      'seeded': seeded,
    };
  }

  factory AppSettings.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const AppSettings();
    return AppSettings(
      operationalExpenses:
          (map['operationalExpenses'] as num?)?.toDouble() ?? 0.0,
      seeded: map['seeded'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppSettings &&
        other.operationalExpenses == operationalExpenses &&
        other.seeded == seeded;
  }

  @override
  int get hashCode => Object.hash(operationalExpenses, seeded);
}
