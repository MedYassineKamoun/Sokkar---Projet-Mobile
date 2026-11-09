/// Un repas décrit en texte libre dans le chat, puis estimé par l'agent (F4).
class Meal {
  const Meal({
    required this.description,
    required this.eatenAt,
    this.label,
    this.estimatedCarbsG,
  });

  /// Texte libre du patient, par exemple « couscous aux légumes, un verre d'eau ».
  final String description;

  final DateTime eatenAt;

  /// « Petit-déjeuner », « Déjeuner »... déduit de l'heure ou saisi.
  final String? label;

  /// Estimation de l'agent. Toujours présentée comme approximative (F4) :
  /// `null` tant que l'agent n'à pas répondu.
  final double? estimatedCarbsG;

  bool get isEstimated => estimatedCarbsG != null;
}
