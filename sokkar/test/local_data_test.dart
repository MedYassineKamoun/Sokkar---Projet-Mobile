import 'package:flutter_test/flutter_test.dart';
import 'package:sokkar/data/app_state.dart';
import 'package:sokkar/data/food_repository.dart';
import 'package:sokkar/models/account.dart';
import 'package:sokkar/models/food_product.dart';
import 'package:sokkar/models/glucose_reading.dart';
import 'package:sokkar/models/meal.dart';
import 'package:sokkar/models/patient_profile.dart';
import 'package:sokkar/services/glucose_units.dart';
import 'package:sokkar/services/safety_rules.dart';

void main() {
  group('Compte local', () {
    test('le mot de passe nest jamais stocké en clair', () {
      final account = Account.create(
        email: 'Patient@Example.COM',
        password: 'motdepasse123',
        consentGivenAt: DateTime(2026, 11, 10),
      );
      expect(account.passwordHash, isNot(contains('motdepasse123')));
      expect(account.passwordHash.length, 64); // SHA-256 en hexadécimal
      expect(account.email, 'patient@example.com');
    });

    test('vérifie le bon mot de passe et refuse les autres', () {
      final account = Account.create(
        email: 'a@b.tn',
        password: 'motdepasse123',
        consentGivenAt: DateTime(2026, 11, 10),
      );
      expect(account.matches('motdepasse123'), isTrue);
      expect(account.matches('motdepasse124'), isFalse);
    });

    test('deux comptes au même mot de passe ont des empreintes différentes',
        () {
      final a = Account.create(
        email: 'a@b.tn',
        password: 'identique',
        consentGivenAt: DateTime(2026, 11, 10),
      );
      final b = Account.create(
        email: 'c@d.tn',
        password: 'identique',
        consentGivenAt: DateTime(2026, 11, 10),
      );
      expect(a.passwordHash, isNot(b.passwordHash));
    });

    test('survit à un aller-retour JSON', () {
      final account = Account.create(
        email: 'a@b.tn',
        password: 'motdepasse123',
        consentGivenAt: DateTime(2026, 11, 10),
      );
      final relu = Account.fromJson(account.toJson());
      expect(relu.matches('motdepasse123'), isTrue);
      expect(relu.consentGivenAt, account.consentGivenAt);
    });
  });

  group('Recherche daliments', () {
    test('la normalisation ignore accents et casse', () {
      expect(FoodRepository.normalize('Crème Brûlée'), 'creme brulee');
      expect(FoodRepository.normalize('PÊCHE'), 'peche');
      expect(FoodRepository.normalize('  Pâtes  '), 'pates');
    });

    test('un Nutri-Score inconnu nest pas une note', () {
      FoodProduct build(String? grade) => FoodProduct.fromJson(
            <String, Object?>{
              'code': '1',
              'nom': 'Test',
              'glucides100g': 10,
              'nutriscore': grade,
            },
          );
      expect(build('unknown').nutriscore, isNull);
      expect(build('not-applicable').nutriscore, isNull);
      expect(build(null).nutriscore, isNull);
      expect(build('C').nutriscore, 'c');
    });

    test('repère les produits riches en sucres ou en fibres', () {
      final produit = FoodProduct.fromJson(<String, Object?>{
        'code': '3017620422003',
        'nom': 'Nutella',
        'glucides100g': 57.5,
        'sucres100g': 56.3,
        'fibres100g': 0.0,
      });
      expect(produit.isSugarHeavy, isTrue);
      expect(produit.isFiberRich, isFalse);
      expect(produit.sugarShare, closeTo(0.979, 0.01));
    });
  });

  group('Repérage des symptômes dans le chat', () {
    test('reconnaît un symptôme durgence malgré les accents', () {
      expect(
        AppState.detectSymptoms('je vomis depuis ce matin'),
        contains(Symptom.vomiting),
      );
      expect(
        AppState.detectSymptoms('j’ai du mal à respirer'),
        contains(Symptom.breathingDifficulty),
      );
      expect(
        AppState.detectSymptoms('jai du mal a respirer'),
        contains(Symptom.breathingDifficulty),
      );
    });

    test('une question banale ne déclenche rien', () {
      expect(
        AppState.detectSymptoms('que puis-je manger ce soir ?'),
        isEmpty,
      );
    });
  });

  group('Sérialisation du journal', () {
    test('une mesure survit à un aller-retour JSON', () {
      final reading = GlucoseReading.entered(
        value: 1.12,
        unit: GlucoseUnit.gPerL,
        moment: MeasurementMoment.fasting,
        takenAt: DateTime(2026, 11, 10, 8, 12),
      );
      final relu = GlucoseReading.fromJson(reading.toJson());
      expect(relu.mgPerDl, closeTo(112, 1e-9));
      expect(relu.moment, MeasurementMoment.fasting);
      expect(relu.enteredUnit, GlucoseUnit.gPerL);
      expect(relu.takenAt, reading.takenAt);
    });

    test('un profil survit à un aller-retour JSON', () {
      const profile = PatientProfile(
        diabetesType: DiabetesType.type1,
        age: 54,
        weightKg: 82,
        heightCm: 175,
        treatment: Treatment.insulin,
        insulinDelivery: InsulinDelivery.pump,
        excludedFoods: <String>['Arachides'],
        activityLevel: ActivityLevel.moderate,
      );
      final relu = PatientProfile.fromJson(profile.toJson());
      expect(relu.diabetesType, DiabetesType.type1);
      expect(relu.insulinDelivery, InsulinDelivery.pump);
      expect(relu.excludedFoods, <String>['Arachides']);
      expect(relu.activityLevel, ActivityLevel.moderate);
    });

    test('le contexte envoyé au modèle ne contient aucune identité', () {
      const profile = PatientProfile(
        diabetesType: DiabetesType.type2,
        age: 54,
        weightKg: 82,
        heightCm: 175,
        treatment: Treatment.tablets,
      );
      final context = profile.toAiContext();
      expect(context.keys, isNot(contains('email')));
      expect(context.keys, isNot(contains('nom')));
      expect(context.toString().toLowerCase(), isNot(contains('@')));
    });

    test('le libellé du repas se déduit de lheure', () {
      expect(Meal.labelFromHour(DateTime(2026, 11, 10, 8)), 'Petit-déjeuner');
      expect(Meal.labelFromHour(DateTime(2026, 11, 10, 13)), 'Déjeuner');
      expect(Meal.labelFromHour(DateTime(2026, 11, 10, 20)), 'Dîner');
      expect(Meal.labelFromHour(DateTime(2026, 11, 10, 16)), 'Collation');
    });
  });
}
