import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sokkar/data/app_state.dart';
import 'package:sokkar/data/database.dart';
import 'package:sokkar/data/repository.dart';
import 'package:sokkar/models/account.dart';
import 'package:sokkar/models/chat_message.dart';
import 'package:sokkar/models/glucose_reading.dart';
import 'package:sokkar/models/meal.dart';
import 'package:sokkar/models/patient_profile.dart';
import 'package:sokkar/services/glucose_units.dart';

/// La base est ouverte en mémoire : chaque test part d'un schéma neuf.
void main() {
  late SokkarDatabase db;
  late SokkarRepository repo;
  late int compteId;

  setUp(() async {
    db = SokkarDatabase(NativeDatabase.memory());
    repo = SokkarRepository(db);
    compteId = await repo.saveAccount(
      Account.create(
        email: 'Patient@Example.COM',
        password: 'motdepasse123',
        consentGivenAt: DateTime(2026, 11, 1),
      ),
    );
  });

  tearDown(() => db.close());

  group('Identité et sexe', () => identiteEtSexe(() => repo));

  group('Compte et profil', () {
    test('le compte se relit', () async {
      final compte = await repo.loadAccount();
      expect(compte, isNotNull);
      expect(compte!.email, 'patient@example.com');
      expect(compte.matches('motdepasse123'), isTrue);
    });

    test('une autre adresse remplace le compte, sans en empiler un second',
        () async {
      // Ce test disait l'inverse, et il avait tort : il verrouillait la
      // réutilisation de la ligne, donc l'héritage du journal d'un patient
      // par le suivant. Une autre adresse est un autre patient — la ligne
      // précédente est effacée, et la cascade emporte son journal (le
      // détail est vérifié dans test/persistance_test.dart).
      final deuxieme = await repo.saveAccount(
        Account.create(
          email: 'autre@example.com',
          password: 'x',
          consentGivenAt: DateTime(2026, 11, 2),
        ),
      );
      expect(deuxieme, isNot(compteId));
      final lignes = await db.select(db.accounts).get();
      expect(lignes, hasLength(1), reason: 'un seul compte par appareil');
      expect(lignes.single.email, 'autre@example.com');
    });

    test('réenregistrer la même adresse garde la même ligne', () async {
      // Un changement de mot de passe ne doit pas effacer le suivi.
      final deuxieme = await repo.saveAccount(
        Account.create(
          email: 'patient@example.com',
          password: 'nouveaumotdepasse',
          consentGivenAt: DateTime(2026, 11, 2),
        ),
      );
      expect(deuxieme, compteId);
      expect(await db.select(db.accounts).get(), hasLength(1));
    });

    test('le profil fait l’aller-retour sans rien perdre', () async {
      const profil = PatientProfile(
        diabetesType: DiabetesType.type1,
        age: 34,
        weightKg: 72,
        heightCm: 175,
        treatment: Treatment.insulin,
        insulinDelivery: InsulinDelivery.pump,
        excludedFoods: <String>['Arachides', 'Gluten'],
        activityLevel: ActivityLevel.moderate,
        preferredUnit: GlucoseUnit.mmolPerL,
      );
      await repo.saveProfile(compteId, profil);
      final relu = await repo.loadProfile(compteId);
      expect(relu!.diabetesType, DiabetesType.type1);
      expect(relu.insulinDelivery, InsulinDelivery.pump);
      expect(relu.excludedFoods, <String>['Arachides', 'Gluten']);
      expect(relu.activityLevel, ActivityLevel.moderate);
      expect(relu.preferredUnit, GlucoseUnit.mmolPerL);
    });
  });

  group('Journal', () {
    test('une mesure revient avec son identifiant', () async {
      final mesure = await repo.addReading(
        compteId,
        GlucoseReading(
          mgPerDl: 112,
          moment: MeasurementMoment.fasting,
          takenAt: DateTime(2026, 11, 10, 8, 12),
        ),
      );
      expect(mesure.id, isNotNull);
      await repo.removeReading(mesure.id!);
      expect(await repo.loadReadings(compteId), isEmpty);
    });

    test('les mesures sortent de la plus récente à la plus ancienne', () async {
      for (final jour in <int>[8, 10, 9]) {
        await repo.addReading(
          compteId,
          GlucoseReading(
            mgPerDl: 100 + jour.toDouble(),
            moment: MeasurementMoment.fasting,
            takenAt: DateTime(2026, 11, jour),
          ),
        );
      }
      final mesures = await repo.loadReadings(compteId);
      expect(mesures.map((r) => r.takenAt.day), <int>[10, 9, 8]);
    });

    test('corriger les glucides d’un repas', () async {
      final repas = await repo.addMeal(
        compteId,
        Meal(description: 'Couscous', eatenAt: DateTime(2026, 11, 10, 13)),
      );
      expect(repas.isEstimated, isFalse);
      await repo.updateMealCarbs(repas.id!, 55);
      final relu = (await repo.loadMeals(compteId)).single;
      expect(relu.estimatedCarbsG, 55);
    });
  });

  group('Conversations', () {
    test('la liste ne charge aucun message mais sait les compter', () async {
      final id = await repo.createConversation(compteId, title: 'Repas');
      for (var i = 0; i < 3; i++) {
        await repo.addMessage(
          id,
          ChatMessage(
            role: i.isEven ? ChatRole.patient : ChatRole.agent,
            text: 'message $i',
            sentAt: DateTime(2026, 11, 10, 12, i),
          ),
        );
      }
      final liste = await repo.loadConversations(compteId);
      expect(liste, hasLength(1));
      expect(liste.single.title, 'Repas');
      expect(liste.single.messageCount, 3);
    });

    test('la plus récemment active remonte en tête', () async {
      final a = await repo.createConversation(compteId, title: 'A');
      final b = await repo.createConversation(compteId, title: 'B');
      await repo.addMessage(
        a,
        ChatMessage(
          role: ChatRole.patient,
          text: 'plus tard',
          sentAt: DateTime(2026, 11, 10, 18),
        ),
      );
      await repo.addMessage(
        b,
        ChatMessage(
          role: ChatRole.patient,
          text: 'plus tôt',
          sentAt: DateTime(2026, 11, 10, 9),
        ),
      );
      final liste = await repo.loadConversations(compteId);
      expect(liste.map((c) => c.title), <String>['A', 'B']);
    });

    test('les messages d’une même seconde gardent leur ordre', () async {
      // Sans l’identifiant comme second critère de tri, la réponse
      // pourrait s’afficher avant la question.
      final id = await repo.createConversation(compteId, title: 'Test');
      final instant = DateTime(2026, 11, 10, 12);
      await repo.addMessage(
        id,
        ChatMessage(role: ChatRole.patient, text: 'question', sentAt: instant),
      );
      await repo.addMessage(
        id,
        ChatMessage(role: ChatRole.agent, text: 'réponse', sentAt: instant),
      );
      final messages = await repo.loadMessages(id);
      expect(messages.map((m) => m.text), <String>['question', 'réponse']);
    });

    test('une conversation ne voit pas les messages d’une autre', () async {
      final a = await repo.createConversation(compteId, title: 'A');
      final b = await repo.createConversation(compteId, title: 'B');
      await repo.addMessage(
        a,
        ChatMessage(
          role: ChatRole.patient,
          text: 'chez A',
          sentAt: DateTime(2026, 11, 10),
        ),
      );
      expect(await repo.loadMessages(b), isEmpty);
      expect((await repo.loadMessages(a)).single.text, 'chez A');
    });

    test('supprimer une conversation emporte ses messages', () async {
      final id = await repo.createConversation(compteId, title: 'A');
      await repo.addMessage(
        id,
        ChatMessage(
          role: ChatRole.patient,
          text: 'bonjour',
          sentAt: DateTime(2026, 11, 10),
        ),
      );
      await repo.deleteConversation(id);
      expect(await db.select(db.messages).get(), isEmpty);
    });
  });

  test('effacer le compte efface tout, en cascade', () async {
    // C’est ce que promet l’écran « effacer mes données ». Sans
    // « PRAGMA foreign_keys = ON », la cascade ne ferait rien.
    await repo.saveProfile(
      compteId,
      const PatientProfile(
        diabetesType: DiabetesType.type2,
        age: 40,
        weightKg: 70,
        heightCm: 170,
        treatment: Treatment.tablets,
      ),
    );
    await repo.addReading(
      compteId,
      GlucoseReading(
        mgPerDl: 112,
        moment: MeasurementMoment.fasting,
        takenAt: DateTime(2026, 11, 10),
      ),
    );
    final conv = await repo.createConversation(compteId, title: 'A');
    await repo.addMessage(
      conv,
      ChatMessage(
        role: ChatRole.patient,
        text: 'bonjour',
        sentAt: DateTime(2026, 11, 10),
      ),
    );

    await repo.eraseEverything();

    expect(await db.select(db.accounts).get(), isEmpty);
    expect(await db.select(db.profiles).get(), isEmpty);
    expect(await db.select(db.glucoseReadings).get(), isEmpty);
    expect(await db.select(db.conversations).get(), isEmpty);
    expect(await db.select(db.messages).get(), isEmpty);
  });

  group('Mémoire de l’agent', () {
    ChatMessage msg(String texte) => ChatMessage(
          role: ChatRole.patient,
          text: texte,
          sentAt: DateTime(2026, 11, 10),
        );

    test('une conversation courte part en entier', () {
      final messages = <ChatMessage>[msg('a'), msg('b'), msg('c')];
      expect(AppState.conversationMemory(messages), hasLength(3));
    });

    test('une conversation trop longue garde les messages récents', () {
      final messages = <ChatMessage>[
        for (var i = 0; i < 40; i++) msg('x' * 1000),
      ];
      final gardes = AppState.conversationMemory(messages);
      expect(gardes.length, lessThan(messages.length));
      // Ce sont bien les derniers qui restent.
      expect(identical(gardes.last, messages.last), isTrue);
    });

    test('un seul message énorme n’est pas jeté', () {
      // Mieux vaut un message trop long que pas de question du tout.
      final messages = <ChatMessage>[msg('x' * (AppState.memoryBudget + 10))];
      expect(AppState.conversationMemory(messages), hasLength(1));
    });

    test('les messages gardés restent dans l’ordre', () {
      final messages = <ChatMessage>[msg('un'), msg('deux'), msg('trois')];
      expect(
        AppState.conversationMemory(messages).map((m) => m.text),
        <String>['un', 'deux', 'trois'],
      );
    });
  });
}

/// L'identité du patient et son sexe, ajoutés à la version 2 du schéma.
///
/// Le partage est volontairement asymétrique : le nom reste sur l'appareil,
/// le sexe part au modèle. Deux tests le vérifient plutôt qu'un commentaire.
/// La base est celle du `setUp` commun : en ouvrir une seconde déclenche
/// un avertissement de drift sur les instances multiples, et n'apporte
/// rien ici.
void identiteEtSexe(SokkarRepository Function() depot) {
  test('le prénom et le nom se relisent', () async {
    await depot().saveAccount(
      Account.create(
        email: 'karim@example.tn',
        password: 'motdepasse123',
        firstName: '  Karim ',
        lastName: 'Ben Salah',
        consentGivenAt: DateTime(2026, 12, 20),
      ),
    );

    final compte = await depot().loadAccount();
    expect(compte!.firstName, 'Karim', reason: 'les espaces sont retirés');
    expect(compte.lastName, 'Ben Salah');
    expect(compte.displayName, 'Karim Ben Salah');
    expect(compte.greetingName, 'Karim');
  });

  test('un compte sans nom se rabat sur l’adresse', () async {
    await depot().saveAccount(
      Account.create(
        email: 'patient@example.tn',
        password: 'motdepasse123',
        consentGivenAt: DateTime(2026, 12, 20),
      ),
    );

    final compte = await depot().loadAccount();
    expect(compte!.displayName, 'patient');
    expect(compte.greetingName, 'patient');
  });

  test('le sexe se relit', () async {
    final id = await depot().saveAccount(
      Account.create(
        email: 'karima@example.tn',
        password: 'motdepasse123',
        consentGivenAt: DateTime(2026, 12, 20),
      ),
    );
    await depot().saveProfile(
      id,
      const PatientProfile(
        diabetesType: DiabetesType.type1,
        age: 31,
        sex: Sex.female,
        weightKg: 62,
        heightCm: 165,
        treatment: Treatment.insulin,
      ),
    );

    final profil = await depot().loadProfile(id);
    expect(profil!.sex, Sex.female);
  });

  test('le sexe part au modèle, le nom jamais', () {
    const profil = PatientProfile(
      diabetesType: DiabetesType.type2,
      age: 54,
      sex: Sex.male,
      weightKg: 82,
      heightCm: 171,
      treatment: Treatment.tablets,
    );
    final contexte = profil.toAiContext();

    expect(contexte['sexe'], 'Homme');
    // Le profil ne porte pas le nom : c'est le compte qui l'a, et il
    // n'entre jamais dans ce contexte.
    expect(contexte.keys, isNot(contains('nom')));
    expect(contexte.keys, isNot(contains('prenom')));
  });

  test('« sans préciser » n’envoie rien plutôt qu’un libellé', () {
    const profil = PatientProfile(
      diabetesType: DiabetesType.type2,
      age: 54,
      weightKg: 82,
      heightCm: 171,
      treatment: Treatment.tablets,
    );
    expect(profil.sex, Sex.unspecified, reason: 'valeur par défaut');
    expect(profil.toAiContext()['sexe'], isNull);
  });
}
