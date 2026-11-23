import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sokkar/data/app_state.dart';
import 'package:sokkar/data/database.dart';
import 'package:sokkar/data/food_repository.dart';
import 'package:sokkar/data/local_store.dart';
import 'package:sokkar/data/repository.dart';

/// La session survit-elle au redémarrage, dans les deux sens ?
///
/// Deux attentes opposées, et il faut les deux :
///
/// - rouvrir l'application ne doit pas redemander le mot de passe au
///   patient qui ne s'est jamais déconnecté ;
/// - mais « Se déconnecter » doit tenir. Il ne tenait pas : le démarrage
///   rouvrait la session dès qu'un compte existait en base, si bien que le
///   bouton n'avait d'effet que jusqu'à la prochaine ouverture.
///
/// On simule le redémarrage en construisant un `AppState` neuf sur la même
/// base et les mêmes préférences — c'est exactement ce que fait le
/// démarrage de l'application.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dossier;
  late File fichier;
  late FoodRepository foods;
  SokkarRepository? ouvert;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    dossier = await Directory.systemTemp.createTemp('sokkar_session');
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

  /// Un démarrage de l'application sur les données déjà présentes.
  ///
  /// On ferme la base précédente avant d'en ouvrir une autre sur le même
  /// fichier : c'est ce que fait un téléphone, et deux instances
  /// simultanées sur un même fichier se marcheraient dessus.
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

  test('au premier lancement, personne n\'est connecté', () async {
    final app = await demarrer();
    expect(app.isSignedIn, isFalse);
    expect(app.account, isNull);
  });

  test('le patient inscrit reste connecté au redémarrage', () async {
    final premier = await demarrer();
    await premier.signUp(
      email: 'patient@example.com',
      password: 'motdepasse123',
    );
    expect(premier.isSignedIn, isTrue);

    final second = await demarrer();
    expect(second.isSignedIn, isTrue,
        reason: 'rouvrir l\'application ne doit pas redemander le mot de '
            'passe à qui ne s\'est pas déconnecté');
    expect(second.account!.email, 'patient@example.com');
  });

  test('la déconnexion tient après le redémarrage', () async {
    final premier = await demarrer();
    await premier.signUp(
      email: 'patient@example.com',
      password: 'motdepasse123',
    );
    await premier.signOut();
    expect(premier.isSignedIn, isFalse);

    final second = await demarrer();
    expect(second.isSignedIn, isFalse,
        reason: 'c\'est tout l\'intérêt du bouton');
    // Se déconnecter n'est pas effacer : le compte et le journal restent.
    expect(second.account, isNotNull);
  });

  test('on se reconnecte avec son mot de passe, et cela tient aussi',
      () async {
    final premier = await demarrer();
    await premier.signUp(
      email: 'patient@example.com',
      password: 'motdepasse123',
    );
    await premier.signOut();

    final second = await demarrer();
    expect(
      await second.signIn(
        email: 'patient@example.com',
        password: 'mauvais',
      ),
      isFalse,
    );
    expect(second.isSignedIn, isFalse);

    expect(
      await second.signIn(
        email: 'Patient@Example.COM',
        password: 'motdepasse123',
      ),
      isTrue,
      reason: 'l\'adresse est normalisée, la casse ne doit pas bloquer',
    );

    final troisieme = await demarrer();
    expect(troisieme.isSignedIn, isTrue);
  });
}
