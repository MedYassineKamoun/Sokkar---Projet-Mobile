import 'package:flutter_test/flutter_test.dart';
import 'package:sokkar/models/glucose_reading.dart';
import 'package:sokkar/models/patient_profile.dart';
import 'package:sokkar/services/safety_rules.dart';

PatientProfile _profile({
  DiabetesType type = DiabetesType.type2,
  Treatment treatment = Treatment.tablets,
  InsulinDelivery delivery = InsulinDelivery.unknown,
}) =>
    PatientProfile(
      diabetesType: type,
      age: 54,
      weightKg: 82,
      heightCm: 175,
      treatment: treatment,
      insulinDelivery: delivery,
    );

void main() {
  group("Seuils d'hypoglycémie", () {
    test('en dessous de 54 mg/dL : urgence', () {
      final alert = SafetyRules.checkGlucose(53);
      expect(alert.level, SafetyLevel.emergency);
      expect(alert.requiresMedicalContact, isTrue);
      expect(alert.blocksExercise, isTrue);
    });

    test('de 54 à 69 mg/dL : règle des 15 g', () {
      for (final value in <double>[54, 60, 69]) {
        final alert = SafetyRules.checkGlucose(value);
        expect(alert.level, SafetyLevel.warning, reason: '$value mg/dL');
        expect(alert.steps.first, contains('15 g'));
        expect(alert.blocksExercise, isTrue);
      }
    });

    test('à partir de 70 mg/dL : rien à signaler', () {
      expect(SafetyRules.checkGlucose(70).level, SafetyLevel.none);
      expect(SafetyRules.checkGlucose(120).level, SafetyLevel.none);
    });

    test("toute alerte d'hypoglycémie court-circuite l'IA", () {
      expect(SafetyRules.checkGlucose(53).skipsAi, isTrue);
      expect(SafetyRules.checkGlucose(60).skipsAi, isTrue);
      expect(SafetyRules.checkGlucose(120).skipsAi, isFalse);
    });
  });

  group('Conseil sportif', () {
    test('jamais de sport en hypoglycémie', () {
      final alert = SafetyRules.checkBeforeExercise(
        profile: _profile(),
        mgPerDl: 60,
      );
      expect(alert.blocksExercise, isTrue);
      expect(alert.level, SafetyLevel.warning);
    });

    test('en dessous de 90 mg/dL : glucides avant de commencer', () {
      final alert = SafetyRules.checkBeforeExercise(
        profile: _profile(),
        mgPerDl: 89,
      );
      expect(alert.level, SafetyLevel.caution);
      expect(alert.message, contains('15 à 30 g'));
    });

    test('de 90 à 250 mg/dL : sport possible', () {
      for (final value in <double>[90, 150, 250]) {
        final alert = SafetyRules.checkBeforeExercise(
          profile: _profile(),
          mgPerDl: value,
        );
        expect(alert.level, SafetyLevel.none, reason: '$value mg/dL');
      }
    });

    test('au-dessus de 250 mg/dL en type 1 : contrôle des cétones', () {
      final alert = SafetyRules.checkBeforeExercise(
        profile: _profile(type: DiabetesType.type1, treatment: Treatment.insulin),
        mgPerDl: 251,
      );
      expect(alert.level, SafetyLevel.warning);
      expect(alert.message, contains('cétones'));
      expect(alert.blocksExercise, isTrue);
    });

    test('au-dessus de 250 mg/dL en type 2 : prudence sans blocage', () {
      final alert = SafetyRules.checkBeforeExercise(
        profile: _profile(),
        mgPerDl: 300,
      );
      expect(alert.level, SafetyLevel.caution);
      expect(alert.blocksExercise, isFalse);
    });
  });

  group('Symptômes', () {
    test("un symptôme d'urgence prime sur une glycémie normale", () {
      final alert = SafetyRules.check(
        profile: _profile(),
        reading: GlucoseReading(
          mgPerDl: 110,
          moment: MeasurementMoment.fasting,
          takenAt: DateTime(2026, 11, 9, 8),
        ),
        symptoms: const <Symptom>[Symptom.confusion],
      );
      expect(alert.level, SafetyLevel.emergency);
      expect(alert.requiresMedicalContact, isTrue);
    });

    test("les signes d'acidocétose sont nommés comme tels", () {
      final alert = SafetyRules.check(
        profile: _profile(),
        symptoms: const <Symptom>[Symptom.fruityBreath, Symptom.vomiting],
      );
      expect(alert.title, contains('acidocétose'));
    });

    test("un symptôme non urgent ne déclenche pas d'alerte", () {
      final alert = SafetyRules.check(
        profile: _profile(),
        symptoms: const <Symptom>[Symptom.sweating],
      );
      expect(alert.level, SafetyLevel.none);
    });
  });

  group('Hyperglycémie persistante', () {
    final now = DateTime(2026, 11, 9, 12);

    List<GlucoseReading> series(List<double> values) => <GlucoseReading>[
          for (var i = 0; i < values.length; i++)
            GlucoseReading(
              mgPerDl: values[i],
              moment: MeasurementMoment.beforeMeal,
              takenAt: now.subtract(Duration(hours: values.length - 1 - i)),
            ),
        ];

    test('sous pompe : au-dessus de 240 mg/dL pendant 3 h', () {
      final alert = SafetyRules.checkPersistentHyperglycemia(
        profile: _profile(
          type: DiabetesType.type1,
          treatment: Treatment.insulin,
          delivery: InsulinDelivery.pump,
        ),
        readings: series(<double>[250, 260, 255, 270]),
        now: now,
      );
      expect(alert.level, SafetyLevel.warning);
    });

    test('sous injections : 250 mg/dL ne suffit pas, le seuil est 300', () {
      final alert = SafetyRules.checkPersistentHyperglycemia(
        profile: _profile(
          type: DiabetesType.type1,
          treatment: Treatment.insulin,
          delivery: InsulinDelivery.injections,
        ),
        readings: series(<double>[250, 260, 255, 270]),
        now: now,
      );
      expect(alert.level, SafetyLevel.none);
    });

    test("une seule valeur basse dans la fenêtre annule l'alerte", () {
      final alert = SafetyRules.checkPersistentHyperglycemia(
        profile: _profile(
          type: DiabetesType.type1,
          treatment: Treatment.insulin,
          delivery: InsulinDelivery.pump,
        ),
        readings: series(<double>[250, 200, 255, 270]),
        now: now,
      );
      expect(alert.level, SafetyLevel.none);
    });

    test('la règle ne concerne pas le type 2', () {
      final alert = SafetyRules.checkPersistentHyperglycemia(
        profile: _profile(),
        readings: series(<double>[300, 320, 310, 330]),
        now: now,
      );
      expect(alert.level, SafetyLevel.none);
    });
  });
}
