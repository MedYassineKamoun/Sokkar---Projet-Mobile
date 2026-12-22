import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sokkar/data/app_state.dart';
import 'package:sokkar/data/database.dart';
import 'package:sokkar/data/demo_data.dart';
import 'package:sokkar/data/food_repository.dart';
import 'package:sokkar/data/local_store.dart';
import 'package:sokkar/data/repository.dart';
import 'package:sokkar/models/patient_profile.dart';
import 'package:sokkar/services/cloud_service.dart';

/// Le miroir Firebase ne doit jamais empêcher l'application de marcher.
///
/// Ces tests tournent sans Firebase initialisé — exactement comme toute la
/// suite, et comme un patient hors connexion. C'est le cas qui compte : le
/// compte local est la référence, et le miroir n'est qu'un supplément.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CloudService sans Firebase', () {
    test('se connecter échoue proprement, au lieu de lever', () async {
      await expectLater(
        CloudService.connecte('patient@example.com', 'motdepasse123'),
        completion(isFalse),
        reason: 'sans Firebase, la connexion ne peut pas réussir, mais elle '
            'doit rendre la main plutôt que remonter une exception dans '
            'l\'écran de connexion',
      );
    });

    test('les autres appels ne lèvent pas non plus', () async {
      await expectLater(
        CloudService.saveProfile(<String, Object?>{'age': 54}),
        completes,
      );
      await expectLater(CloudService.signOut(), completes);
      await expectLater(CloudService.erase(), completes);
    });
  });

  group('Le compte de démonstration ne part pas dans le cloud', () {
    test('son adresse est exclue du miroir', () {
      expect(AppState.miroirAutorise(JeuDeDemonstration.email), isFalse);
    });

    test('la casse et les espaces ne contournent pas l\'exclusion', () {
      expect(AppState.miroirAutorise(' Demo@Sokkar.TN '), isFalse);
    });

    test('un compte de patient, lui, a bien un miroir', () {
      expect(AppState.miroirAutorise('patient@example.com'), isTrue);
    });
  });

  group('L\'application marche quand même', () {
    late Directory dossier;
    late File fichier;
    late FoodRepository foods;
    SokkarRepository? ouvert;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      dossier = await Directory.systemTemp.createTemp('sokkar_miroir');
      fichier = File('${dossier.path}/sokkar.sqlite');
      foods = await FoodRepository.load();
    });

    tearDown(() async {
      await ouvert?.close();
      ouvert = null;
      if (await dossier.exists()) {
        await dossier.delete(recursive: true);
      }
    });

    Future<AppState> demarrer() async {
      await ouvert?.close();
      final repo = SokkarRepository(SokkarDatabase(NativeDatabase(fichier)));
      ouvert = repo;
      return AppState.forTesting(
        store: await LocalStore.open(),
        repository: repo,
        foods: foods,
      );
    }

    test('s\'inscrire et enregistrer son profil aboutit sans Firebase',
        () async {
      final app = await demarrer();
      await app.signUp(
        email: 'patient@example.com',
        password: 'motdepasse123',
        firstName: 'Karim',
        lastName: 'Ben Salah',
      );
      expect(app.isSignedIn, isTrue);

      await app.saveProfile(
        const PatientProfile(
          diabetesType: DiabetesType.type2,
          age: 54,
          sex: Sex.male,
          weightKg: 82,
          heightCm: 174,
          treatment: Treatment.tablets,
        ),
      );
      expect(app.profile, isNotNull,
          reason: 'le profil est enregistré en local même si Firestore est '
              'injoignable : l\'écriture dans le cloud n\'est pas attendue');
    });

    test('effacer ses données aboutit sans Firebase', () async {
      final app = await demarrer();
      await app.signUp(
        email: 'patient@example.com',
        password: 'motdepasse123',
      );
      await app.eraseEverything();
      expect(app.account, isNull);
      expect(app.isSignedIn, isFalse);
    });
  });
}
