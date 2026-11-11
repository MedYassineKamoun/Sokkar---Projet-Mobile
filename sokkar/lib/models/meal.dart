/// Un repas décrit en texte libre dans le chat, puis estimé par l'agent (F4).
class Meal {
  const Meal({
    required this.description,
    required this.eatenAt,
    this.id,
    this.label,
    this.estimatedCarbsG,
  });

  factory Meal.fromJson(Map<String, Object?> json) => Meal(
        description: json['description'] as String? ?? '',
        eatenAt: DateTime.parse(json['eatenAt'] as String),
        label: json['label'] as String?,
        estimatedCarbsG: (json['estimatedCarbsG'] as num?)?.toDouble(),
      );


  /// Identifiant de la ligne en base. Nul tant que le repas n'a pas été
  /// enregistré : c'est SQLite qui l'attribue.
  final int? id;

  /// Texte libre du patient, par exemple « couscous aux légumes, un verre d'eau ».
  final String description;

  final DateTime eatenAt;

  /// « Petit-déjeuner », « Déjeuner »... déduit de l'heure ou saisi.
  final String? label;

  /// Estimation de l'agent. Toujours présentée comme approximative (F4) :
  /// `null` tant que l'agent n'a pas répondu.
  final double? estimatedCarbsG;

  bool get isEstimated => estimatedCarbsG != null;

  Meal copyWith({int? id, double? estimatedCarbsG, String? label}) => Meal(
        id: id ?? this.id,
        description: description,
        eatenAt: eatenAt,
        label: label ?? this.label,
        estimatedCarbsG: estimatedCarbsG ?? this.estimatedCarbsG,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'description': description,
        'eatenAt': eatenAt.toIso8601String(),
        'label': label,
        'estimatedCarbsG': estimatedCarbsG,
      };

  /// Déduit « Petit-déjeuner », « Déjeuner », « Dîner » ou « Collation »
  /// de l'heure du repas, quand le patient ne l'a pas précisé.
  static String labelFromHour(DateTime at) {
    final h = at.hour;
    if (h < 11) {
      return 'Petit-déjeuner';
    }
    if (h < 15) {
      return 'Déjeuner';
    }
    if (h >= 18 && h < 23) {
      return 'Dîner';
    }
    return 'Collation';
  }
}
