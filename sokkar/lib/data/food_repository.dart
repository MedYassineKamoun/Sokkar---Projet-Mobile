import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/food_product.dart';

/// Base d'aliments embarquée dans l'application (F5).
///
/// Elle remplace l'appel direct à Open Food Facts : les données ont été
/// extraites une fois et figées dans `assets/aliments.json`, ce qui rend le
/// scan utilisable sans connexion.
///
/// Conséquence à connaître : la base ne se met pas à jour toute seule. Un
/// produit absent doit être saisi à la main, et les valeurs vieillissent.
/// Relancer l'extraction met le fichier à jour.
class FoodRepository {
  FoodRepository._(this._byBarcode, this.source, this.extractedOn);

  static FoodRepository? _instance;

  final Map<String, FoodProduct> _byBarcode;

  /// Attribution, imposée par la licence ODbL d'Open Food Facts.
  final String source;

  final String extractedOn;

  int get count => _byBarcode.length;

  Iterable<FoodProduct> get all => _byBarcode.values;

  static Future<FoodRepository> load() async {
    final existing = _instance;
    if (existing != null) {
      return existing;
    }

    final raw = await rootBundle.loadString('assets/aliments.json');
    final doc = jsonDecode(raw) as Map<String, Object?>;
    final list = (doc['produits'] as List<Object?>? ?? <Object?>[])
        .whereType<Map<String, Object?>>()
        .map(FoodProduct.fromJson)
        .where((p) => p.code.isNotEmpty);

    final byBarcode = <String, FoodProduct>{
      for (final product in list) product.code: product,
    };

    return _instance = FoodRepository._(
      byBarcode,
      doc['source'] as String? ?? 'Open Food Facts',
      doc['extraitLe'] as String? ?? '',
    );
  }

  /// Recherche par code-barres. `null` quand le produit n'est pas dans la
  /// base : l'écran de scan doit proposer la saisie manuelle.
  FoodProduct? byBarcode(String code) => _byBarcode[code.trim()];

  /// Recherche par nom, insensible à la casse et aux accents.
  List<FoodProduct> search(String query, {int limit = 30}) {
    final needle = normalize(query);
    if (needle.isEmpty) {
      return const <FoodProduct>[];
    }

    final starts = <FoodProduct>[];
    final contains = <FoodProduct>[];
    for (final product in _byBarcode.values) {
      final name = normalize(product.name);
      if (name.startsWith(needle)) {
        starts.add(product);
      } else if (name.contains(needle) ||
          normalize(product.brand ?? '').contains(needle)) {
        contains.add(product);
      }
      if (starts.length >= limit) {
        break;
      }
    }

    return <FoodProduct>[...starts, ...contains].take(limit).toList();
  }

  /// Retire les accents et met en minuscules, pour que « crème » et « creme »
  /// donnent le même résultat.
  static String normalize(String input) {
    const accented = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
    const plain = 'aaaaaaceeeeiiiinooooouuuuyyoa';
    final buffer = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      final index = accented.indexOf(char);
      buffer.write(index == -1 ? char : plain[index]);
    }
    return buffer.toString().trim();
  }
}
