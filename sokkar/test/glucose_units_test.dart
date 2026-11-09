import 'package:flutter_test/flutter_test.dart';
import 'package:sokkar/services/glucose_units.dart';

void main() {
  group('Conversions (section 9 du cahier des charges)', () {
    test('1 g/L vaut 100 mg/dL', () {
      expect(GlucoseUnits.toMgPerDl(1, GlucoseUnit.gPerL), 100);
      expect(GlucoseUnits.toMgPerDl(1.12, GlucoseUnit.gPerL), closeTo(112, 1e-9));
    });

    test('mmol/L vaut mg/dL divisé par 18', () {
      expect(GlucoseUnits.fromMgPerDl(180, GlucoseUnit.mmolPerL), 10);
      expect(GlucoseUnits.toMgPerDl(10, GlucoseUnit.mmolPerL), 180);
    });

    test("mg/dL est l'unité canonique, inchangée", () {
      expect(GlucoseUnits.toMgPerDl(112, GlucoseUnit.mgPerDl), 112);
      expect(GlucoseUnits.fromMgPerDl(112, GlucoseUnit.mgPerDl), 112);
    });

    test('aller-retour dans chaque unité', () {
      for (final unit in GlucoseUnit.values) {
        final back = GlucoseUnits.toMgPerDl(
          GlucoseUnits.fromMgPerDl(112, unit),
          unit,
        );
        expect(back, closeTo(112, 1e-9), reason: 'unité ${unit.label}');
      }
    });
  });

  group('Affichage', () {
    test('utilise la virgule décimale et le bon nombre de décimales', () {
      expect(GlucoseUnits.format(112, GlucoseUnit.gPerL), '1,12 g/L');
      expect(GlucoseUnits.format(112, GlucoseUnit.mgPerDl), '112 mg/dL');
      expect(GlucoseUnits.format(180, GlucoseUnit.mmolPerL), '10,0 mmol/L');
    });
  });
}
