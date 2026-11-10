/// Unités de glycémie acceptées par l'application (F8).
///
/// En Tunisie les résultats sont le plus souvent donnés en g/L, mais les
/// seuils de référence sont publiés en mg/dL : tout est donc stocké en
/// mg/dL et converti à l'affichage.
///
/// Conversions du cahier des charges (section 9) :
///   1 g/L  = 100 mg/dL
///   mmol/L = mg/dL / 18
enum GlucoseUnit {
  mgPerDl('mg/dL', 0),
  gPerL('g/L', 2),
  mmolPerL('mmol/L', 1);

  const GlucoseUnit(this.label, this.decimals);

  final String label;

  /// Nombre de décimales à afficher pour cette unité.
  final int decimals;

  static GlucoseUnit fromName(String? name) => GlucoseUnit.values.firstWhere(
        (u) => u.name == name,
        orElse: () => GlucoseUnit.gPerL,
      );
}

abstract final class GlucoseUnits {
  static const _mmolFactor = 18.0;
  static const _gPerLFactor = 100.0;

  /// Convertit une valeur saisie dans [unit] vers la valeur canonique mg/dL.
  static double toMgPerDl(double value, GlucoseUnit unit) => switch (unit) {
        GlucoseUnit.mgPerDl => value,
        GlucoseUnit.gPerL => value * _gPerLFactor,
        GlucoseUnit.mmolPerL => value * _mmolFactor,
      };

  /// Convertit une valeur canonique mg/dL vers [unit].
  static double fromMgPerDl(double mgPerDl, GlucoseUnit unit) =>
      switch (unit) {
        GlucoseUnit.mgPerDl => mgPerDl,
        GlucoseUnit.gPerL => mgPerDl / _gPerLFactor,
        GlucoseUnit.mmolPerL => mgPerDl / _mmolFactor,
      };

  /// Valeur formatée prête à afficher, par exemple `1,12 g/L`.
  ///
  /// La virgule décimale est utilisée : l'application est en francais.
  static String format(double mgPerDl, GlucoseUnit unit) {
    final converted = fromMgPerDl(mgPerDl, unit);
    final text = converted.toStringAsFixed(unit.decimals).replaceAll('.', ',');
    return '$text ${unit.label}';
  }
}
