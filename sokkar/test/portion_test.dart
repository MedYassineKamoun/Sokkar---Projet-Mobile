import 'package:flutter_test/flutter_test.dart';
import 'package:sokkar/models/food_product.dart';

/// La quantité consommée, sur la fiche d'un produit scanné.
///
/// Jusqu'ici le journal enregistrait toujours les valeurs pour 100 g,
/// quelle que soit la portion réellement mangée. Ces tests fixent les deux
/// morceaux du calcul : la conversion, et la portion proposée au départ.
FoodProduct _produit({String? quantite, double glucides = 12}) => FoodProduct(
      code: '6190000000000',
      name: 'Produit de test',
      quantity: quantite,
      carbs100g: glucides,
    );

void main() {
  group('Glucides pour une portion', () {
    test('la règle de trois part des valeurs pour 100 g', () {
      final p = _produit(glucides: 68);
      expect(p.carbsFor(100), 68);
      expect(p.carbsFor(50), 34);
      expect(p.carbsFor(125), closeTo(85, 0.001));
    });

    test('une portion nulle ne compte aucun glucide', () {
      expect(_produit(glucides: 68).carbsFor(0), 0);
    });
  });

  group('Portion proposée au départ', () {
    test('les grammes du paquet sont repris tels quels', () {
      expect(_produit(quantite: '125 g').packGrams, 125);
      expect(_produit(quantite: '125g').packGrams, 125);
      expect(_produit(quantite: '  250 G  ').packGrams, 250);
    });

    test('les volumes sont comptés comme des grammes', () {
      expect(_produit(quantite: '330 ml').packGrams, 330);
      expect(_produit(quantite: '33 cl').packGrams, 330);
      expect(_produit(quantite: '1,5 l').packGrams, 1500);
      expect(_produit(quantite: '1 kg').packGrams, 1000);
    });

    test('une mention illisible ne propose rien', () {
      // Mieux vaut retomber sur 100 g que deviner : « 4 x 100 g » est un
      // lot, pas une portion, et « 1 pièce » ne se convertit pas.
      expect(_produit(quantite: '4 x 100 g').packGrams, isNull);
      expect(_produit(quantite: '1 pièce').packGrams, isNull);
      expect(_produit(quantite: 'environ 200 g').packGrams, isNull);
      expect(_produit(quantite: '').packGrams, isNull);
      expect(_produit().packGrams, isNull);
    });

    test('une taille aberrante est écartée', () {
      expect(_produit(quantite: '50 kg').packGrams, isNull);
    });
  });

  group('Sur des libellés réels d’Open Food Facts', () {
    test('les quantités lisibles donnent des portions plausibles', () {
      // Relevés dans assets/aliments.json : la règle doit tenir sur les
      // libellés que la base contient vraiment, pas seulement sur des
      // exemples choisis.
      const echantillon = <String, int?>{
        '25 cl': 250,
        '190g': 190,
        '1 L': 1000,
        '500 ml': 500,
      };
      echantillon.forEach((libelle, attendu) {
        expect(_produit(quantite: libelle).packGrams, attendu,
            reason: 'pour « $libelle »');
      });
    });
  });
}
