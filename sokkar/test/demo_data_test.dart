import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sokkar/data/app_state.dart';
import 'package:sokkar/data/database.dart';
import 'package:sokkar/data/demo_data.dart';
import 'package:sokkar/data/food_repository.dart';
import 'package:sokkar/data/local_store.dart';
import 'package:sokkar/data/repository.dart';
import 'package:sokkar/models/chat_message.dart';

/// Le jeu de démonstration remplit-il vraiment l'application ?
///
/// Il existe pour une seule raison : qu'une démonstration ne s'ouvre pas
/// sur des écrans vides. Ce test vérifie donc ce qui serait visible — un
/// graphique garni, une moyenne calculable, des repas estimés, une alerte
/// de sécurité dans l'historique — et non pas seulement que la fonction
/// s'exécute sans erreur.
///
/// Il vérifie aussi les deux garde-fous : rien dans le futur, et aucun
/// écrasement d'un journal déjà rempli.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FoodRepository foods;
  SokkarRepository? ouvert;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    foods = await FoodRepository.load();
  });

  tearDown(() async {
    await ouvert?.close();
    ouvert = null;
  });

  Future<AppState> appAvecCompte() async {
    final repo = SokkarRepository(SokkarDatabase(NativeDatabase.memory()));
    ouvert = repo;
    final app = await AppState.forTesting(
      store: await LocalStore.open(),
      repository: repo,
      foods: foods,
    );
    // Une adresse quelconque, pas celle de la démonstration : ces
    // tests-ci portent sur le chargement lui-même, qu'ils appellent
    // à la main. Le compte `demo@sokkar.tn` a ses propres tests, plus
    // bas, parce qu'il se remplit tout seul à l'inscription.
    await app.signUp(email: 'patient@example.tn', password: 'motdepasse');
    return app;
  }

  /// Une application fraîchement installée : aucun compte, journal vide.
  Future<AppState> appVierge() async {
    final repo = SokkarRepository(SokkarDatabase(NativeDatabase.memory()));
    ouvert = repo;
    return AppState.forTesting(
      store: await LocalStore.open(),
      repository: repo,
      foods: foods,
    );
  }

  test('le journal passe de vide à rempli', () async {
    final app = await appAvecCompte();
    expect(app.journalVide, isTrue);

    expect(await app.chargerJeuDeDemonstration(), isTrue);

    expect(app.journalVide, isFalse);
    expect(app.profile, isNotNull);
    expect(app.profile!.age, JeuDeDemonstration.profil.age);
    // Trois mesures par jour sur trois semaines, moins celles du jour qui
    // n'ont pas encore eu lieu.
    expect(app.readings.length, greaterThan(55));
    expect(app.meals.length, greaterThan(8));
    expect(app.activities, isNotEmpty);
  });

  test('les écrans d\'accueil ont de quoi s\'afficher', () async {
    final app = await appAvecCompte();
    await app.chargerJeuDeDemonstration();

    // Le graphique des sept derniers jours et la moyenne : les deux
    // éléments que le professeur verra en premier.
    expect(app.readingsLast7Days.length, greaterThan(15));
    expect(app.averageLast7DaysMgPerDl, isNotNull);
    expect(app.latestReading, isNotNull);

    // La dernière mesure est récente et dans une plage calme : la
    // démonstration ne s'ouvre pas sur une alerte.
    final dernier = app.latestReading!;
    expect(DateTime.now().difference(dernier.takenAt).inHours, lessThan(2));
    expect(dernier.mgPerDl, inInclusiveRange(70, 180));
  });

  test('aucune donnée n\'est datée du futur', () async {
    final app = await appAvecCompte();
    await app.chargerJeuDeDemonstration();
    final maintenant = DateTime.now();

    for (final m in app.readings) {
      expect(m.takenAt.isAfter(maintenant), isFalse,
          reason: 'mesure dans le futur : ${m.takenAt}');
    }
    for (final r in app.meals) {
      expect(r.eatenAt.isAfter(maintenant), isFalse,
          reason: 'repas dans le futur : ${r.eatenAt}');
    }
    for (final a in app.activities) {
      expect(a.startedAt.isAfter(maintenant), isFalse,
          reason: 'activité dans le futur : ${a.startedAt}');
    }
  });

  test('les glucides des repas viennent de la base d\'aliments', () async {
    final app = await appAvecCompte();
    await app.chargerJeuDeDemonstration();

    // Aucune valeur n'est écrite en dur dans le jeu de données : si un
    // repas porte une estimation, c'est que l'agent l'a calculée.
    final estimes = app.meals.where((m) => m.isEstimated).toList();
    expect(estimes, isNotEmpty);
    for (final m in estimes) {
      expect(m.estimatedCarbsG, greaterThanOrEqualTo(0));
      expect(m.estimatedCarbsG, lessThan(500));
    }
  });

  test('l\'historique du chat contient une vraie alerte de sécurité',
      () async {
    final app = await appAvecCompte();
    await app.chargerJeuDeDemonstration();

    expect(app.conversations.length, greaterThanOrEqualTo(4));

    // On ouvre chaque conversation et on cherche le message d'alerte.
    var alertes = 0;
    for (final c in app.conversations) {
      await app.openConversation(c.id);
      alertes += app.chat.where((m) => m.isSafetyAlert).length;
      // Chaque conversation a une question et une réponse.
      expect(app.chat.where((m) => m.role == ChatRole.patient), isNotEmpty);
      expect(app.chat.where((m) => m.role == ChatRole.agent), isNotEmpty);
    }
    expect(alertes, 1);
  });

  test('un journal déjà rempli n\'est jamais écrasé', () async {
    final app = await appAvecCompte();
    expect(await app.chargerJeuDeDemonstration(), isTrue);
    final mesuresApresLePremier = app.readings.length;

    // Deuxième appel : il doit refuser, pas empiler un second jeu.
    expect(await app.chargerJeuDeDemonstration(), isFalse);
    expect(app.readings.length, mesuresApresLePremier);
  });

  test('deux chargements donnent le même journal', () async {
    final instant = DateTime(2026, 12, 19, 15, 30);
    final a = JeuDeDemonstration.mesures(instant);
    final b = JeuDeDemonstration.mesures(instant);

    expect(a.length, b.length);
    for (var i = 0; i < a.length; i++) {
      expect(a[i].mgPerDl, b[i].mgPerDl);
      expect(a[i].takenAt, b[i].takenAt);
    }
  });

  test('s’inscrire avec l’adresse de démonstration remplit le journal',
      () async {
    final app = await appVierge();

    await app.signUp(
      email: JeuDeDemonstration.email,
      password: JeuDeDemonstration.motDePasse,
    );

    expect(app.isSignedIn, isTrue);
    expect(app.journalVide, isFalse,
        reason: 'le journal doit arriver rempli, sans autre geste');
    expect(app.profile, isNotNull,
        reason: 'le questionnaire doit être déjà répondu');
  });

  test('une autre adresse ne déclenche aucune démonstration', () async {
    final app = await appVierge();

    await app.signUp(email: 'patient@example.tn', password: 'motdepasse');

    expect(app.journalVide, isTrue);
    expect(app.profile, isNull);
  });

  test('l’adresse de démonstration est insensible à la casse', () async {
    final app = await appVierge();

    await app.signUp(
      email: '  Demo@Sokkar.TN  ',
      password: JeuDeDemonstration.motDePasse,
    );

    expect(app.journalVide, isFalse);
  });
  test('la démonstration est installée sur un appareil vierge', () async {
    final app = await appVierge();

    expect(await app.installeLaDemonstration(), isTrue);

    expect(app.account?.email, JeuDeDemonstration.email);
    expect(app.journalVide, isFalse);
    expect(app.isSignedIn, isFalse,
        reason: 'on doit arriver sur l’écran de connexion, pas dedans');

    final ok = await app.signIn(
      email: JeuDeDemonstration.email,
      password: JeuDeDemonstration.motDePasse,
    );
    expect(ok, isTrue, reason: 'le compte doit s’ouvrir comme un autre');
    expect(app.isSignedIn, isTrue);
  });

  test('la démonstration ne s’installe jamais par-dessus un patient',
      () async {
    final app = await appAvecCompte();

    expect(await app.installeLaDemonstration(), isFalse);

    expect(app.account?.email, 'patient@example.tn');
    expect(app.journalVide, isTrue);
  });
}
