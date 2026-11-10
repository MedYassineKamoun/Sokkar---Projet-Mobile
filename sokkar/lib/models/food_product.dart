/// Un produit de la base d'aliments embarquée (`assets/aliments.json`).
///
/// Les valeurs sont données pour 100 g. Elles viennent d'Open Food Facts,
/// extraites une fois et figées dans l'application : aucun appel réseau n'est
/// fait au moment du scan.
class FoodProduct {
  const FoodProduct({
    required this.code,
    required this.name,
    required this.carbs100g,
    this.brand,
    this.quantity,
    this.sugars100g,
    this.fiber100g,
    this.proteins100g,
    this.fat100g,
    this.salt100g,
    this.energyKcal100g,
    this.nutriscore,
  });

  factory FoodProduct.fromJson(Map<String, Object?> json) => FoodProduct(
        code: json['code'] as String? ?? '',
        name: json['nom'] as String? ?? '',
        brand: json['marque'] as String?,
        quantity: json['quantite'] as String?,
        carbs100g: (json['glucides100g'] as num?)?.toDouble() ?? 0,
        sugars100g: (json['sucres100g'] as num?)?.toDouble(),
        fiber100g: (json['fibres100g'] as num?)?.toDouble(),
        proteins100g: (json['proteines100g'] as num?)?.toDouble(),
        fat100g: (json['lipides100g'] as num?)?.toDouble(),
        salt100g: (json['sel100g'] as num?)?.toDouble(),
        energyKcal100g: (json['energieKcal100g'] as num?)?.toDouble(),
        nutriscore: _grade(json['nutriscore'] as String?),
      );

  /// Open Food Facts renvoie parfois « unknown » ou « not-applicable ».
  /// Ce n'est pas une note : on ne garde que les lettres a à e.
  static String? _grade(String? raw) {
    if (raw == null) {
      return null;
    }
    final value = raw.trim().toLowerCase();
    return const <String>{'a', 'b', 'c', 'd', 'e'}.contains(value)
        ? value
        : null;
  }

  /// Code-barres.
  final String code;

  final String name;
  final String? brand;
  final String? quantity;

  final double carbs100g;
  final double? sugars100g;
  final double? fiber100g;
  final double? proteins100g;
  final double? fat100g;
  final double? salt100g;
  final double? energyKcal100g;

  /// Lettre a à e, telle que publiée par Open Food Facts.
  final String? nutriscore;

  /// Part de sucres dans les glucides, utile pour l'avis de l'agent.
  double? get sugarShare =>
      (sugars100g != null && carbs100g > 0) ? sugars100g! / carbs100g : null;

  /// Un produit riche en fibres fait monter la glycémie plus lentement.
  bool get isFiberRich => (fiber100g ?? 0) >= 3;

  bool get isSugarHeavy => (sugars100g ?? 0) >= 22.5;

  String get displayName =>
      brand == null || brand!.isEmpty ? name : '$name · $brand';
}
