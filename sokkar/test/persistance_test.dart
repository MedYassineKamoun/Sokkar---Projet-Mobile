import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sokkar/data/database.dart';
import 'package:sokkar/data/repository.dart';
import 'package:sokkar/models/account.dart';
import 'package:sokkar/models/activity.dart';
import 'package:sokkar/models/chat_message.dart';
import 'package:sokkar/models/glucose_reading.dart';
import 'package:sokkar/models/meal.dart';
import 'package:sokkar/models/patient_profile.dart';
import 'package:sokkar/services/glucose_units.dart';

/// Est-ce que les données survivent à la fermeture de l'application ?
///
/// Les autres tests ouvrent la base **en mémoire** : ils vérifient que les
/// requêtes sont justes, jamais que quoi que ce soit est écrit sur le
/// disque. C'est une question différente, et c'est celle qui compte pour un
/// patient qui rouvre Sokkar le lendemain.
///
/// On écrit donc dans un vrai fichier, on ferme la base — comme le ferait
/// un téléphone qui tue l'application — puis on rouvre le même fichier avec
/// une instance neuve et on relit tout.
void main() {
  late Directory dossier;
  late File fichier;

  setUp(() async {
    dossier = await Directory.systemTemp.createTemp('sokkar_persistance');
    fichier = File('${dossier.path}/sokkar.sqlite');
  });

  tearDown(() async {
    if (await dossier.exists()) {
      await dossier.delete(recursive: true);
    }
  });

  SokkarRepository ouvrir() =>
      SokkarRepository(SokkarDatabase(NativeDatabase(fichier)));

  test('tout se relit après la fermeture de l\'application', () async {
    // --- première session : le patient s'inscrit et se sert de l'app ------
    final premiere = ouvrir();

    final compteId = await premiere.saveAccount(
      Account.create(
        email: 'patient@example.com',
        password: 'motdepasse123',
        consentGivenAt: DateTime(2026, 11, 20),
      ),
    );

    await premiere.saveProfile(
      compteId,
      const PatientProfile(
        diabetesType: DiabetesType.type2,
        age: 40,
        weightKg: 75,
        heightCm: 170,
        treatment: Treatment.tablets,
        excludedFoods: <String>['Gluten', 'Lait'],
        activityLevel: ActivityLevel.moderate,
        preferredUnit: GlucoseUnit.gPerL,
      ),
    );

    await premiere.addReading(
      compteId,
      GlucoseReading(
        mgPerDl: 112,
        moment: MeasurementMoment.fasting,
        takenAt: DateTime(2026, 11, 20, 8, 12),
      ),
    );

    final repas = await premiere.addMeal(
      compteId,
      Meal(description: 'Couscous aux légumes', eatenAt: DateTime(2026, 11, 20, 13)),
    );
    await premiere.updateMealCarbs(repas.id!, 55);

    await premiere.addActivity(
      compteId,
      Activity(
        type: 'Marche',
        durationMinutes: 25,
        intensity: ActivityIntensity.moderate,
        startedAt: DateTime(2026, 11, 20, 18),
      ),
    );

    final conversationId =
        await premiere.createConversation(compteId, title: 'Mon dîner');
    await premiere.addMessage(
      conversationId,
      ChatMessage(
        role: ChatRole.patient,
        text: 'Que puis-je manger ce soir ?',
        sentAt: DateTime(2026, 11, 20, 19),
      ),
    );
    await premiere.addMessage(
      conversationId,
      ChatMessage(
        role: ChatRole.agent,
        text: 'Un plat de légumes et une source de protéines.',
        sentAt: DateTime(2026, 11, 20, 19, 0, 1),
      ),
    );

    // L'application se ferme.
    await premiere.close();

    expect(await fichier.exists(), isTrue,
        reason: 'la base doit exister sur le disque, pas seulement en mémoire');
    expect(await fichier.length(), greaterThan(0));

    // --- seconde session : le patient rouvre Sokkar le lendemain ----------
    final seconde = ouvrir();
    addTearDown(seconde.close);

    final id = await seconde.accountId();
    expect(id, isNotNull, reason: 'le compte doit être retrouvé au démarrage');

    final compte = await seconde.loadAccount();
    expect(compte!.email, 'patient@example.com');
    expect(compte.matches('motdepasse123'), isTrue,
        reason: 'le sel et l\'empreinte doivent être relus tels quels');
    expect(compte.matches('mauvais'), isFalse);

    final profil = await seconde.loadProfile(id!);
    expect(profil!.age, 40);
    expect(profil.diabetesType, DiabetesType.type2);
    expect(profil.treatment, Treatment.tablets);
    expect(profil.excludedFoods, <String>['Gluten', 'Lait']);
    expect(profil.preferredUnit, GlucoseUnit.gPerL);

    final mesures = await seconde.loadReadings(id);
    expect(mesures, hasLength(1));
    expect(mesures.single.mgPerDl, 112);
    expect(mesures.single.takenAt, DateTime(2026, 11, 20, 8, 12));

    final repasRelus = await seconde.loadMeals(id);
    expect(repasRelus, hasLength(1));
    expect(repasRelus.single.description, 'Couscous aux légumes');
    expect(repasRelus.single.estimatedCarbsG, 55);

    final activites = await seconde.loadActivities(id);
    expect(activites, hasLength(1));
    expect(activites.single.type, 'Marche');
    expect(activites.single.durationMinutes, 25);

    final conversations = await seconde.loadConversations(id);
    expect(conversations, hasLength(1));
    expect(conversations.single.title, 'Mon dîner');
    expect(conversations.single.messageCount, 2);

    final messages = await seconde.loadMessages(conversations.single.id);
    expect(messages, hasLength(2));
    expect(messages.first.role, ChatRole.patient);
    expect(messages.first.text, 'Que puis-je manger ce soir ?');
    expect(messages.last.role, ChatRole.agent);
  });

  test('« effacer mes données » efface vraiment le disque', () async {
    // L'inverse du test précédent, et il compte autant : une application de
    // santé qui dit effacer doit effacer, y compris ce qui est déjà écrit.
    final premiere = ouvrir();
    final compteId = await premiere.saveAccount(
      Account.create(
        email: 'patient@example.com',
        password: 'motdepasse123',
        consentGivenAt: DateTime(2026, 11, 20),
      ),
    );
    await premiere.addReading(
      compteId,
      GlucoseReading(
        mgPerDl: 112,
        moment: MeasurementMoment.fasting,
        takenAt: DateTime(2026, 11, 20, 8, 12),
      ),
    );
    final conversationId =
        await premiere.createConversation(compteId, title: 'Mon dîner');
    await premiere.addMessage(
      conversationId,
      ChatMessage(
        role: ChatRole.patient,
        text: 'Bonjour',
        sentAt: DateTime(2026, 11, 20, 19),
      ),
    );
    await premiere.eraseEverything();
    await premiere.close();

    final seconde = ouvrir();
    addTearDown(seconde.close);
    expect(await seconde.accountId(), isNull);
    expect(await seconde.loadAccount(), isNull);
    // Les messages partent avec la conversation : c'est la cascade, et elle
    // n'opère que si `PRAGMA foreign_keys = ON` a bien été posé.
    expect(await seconde.loadMessages(conversationId), isEmpty);
  });

  group('Un appareil, un patient', () {
    late SokkarRepository repo;

    setUp(() {
      repo = ouvrir();
      addTearDown(repo.close);
    });

    Future<int> inscrire(String email) => repo.saveAccount(
          Account.create(
            email: email,
            password: 'motdepasse123',
            consentGivenAt: DateTime(2026, 11, 20),
          ),
        );

    Future<void> noterUneMesure(int compteId) => repo.addReading(
          compteId,
          GlucoseReading(
            mgPerDl: 112,
            moment: MeasurementMoment.fasting,
            takenAt: DateTime(2026, 11, 20, 8),
          ),
        );

    test('une autre adresse ne récupère pas le journal du précédent',
        () async {
      // Le défaut qu'on ferme ici : la ligne du compte était réutilisée, et
      // le nouveau patient voyait les glycémies de l'ancien. Sur une
      // application de diabète, l'agent lit ce journal pour conseiller.
      final alice = await inscrire('alice@example.com');
      await noterUneMesure(alice);
      expect(await repo.loadReadings(alice), hasLength(1));

      final bob = await inscrire('bob@example.com');
      expect((await repo.loadAccount())!.email, 'bob@example.com');
      expect(await repo.loadReadings(bob), isEmpty,
          reason: 'Bob ne doit rien voir des mesures d\'Alice');
      expect(bob, isNot(alice),
          reason: 'un autre patient, donc une autre ligne');
    });

    test('la même adresse garde son historique', () async {
      // Un changement de mot de passe ne doit pas effacer le suivi.
      final premier = await inscrire('alice@example.com');
      await noterUneMesure(premier);

      final second = await repo.saveAccount(
        Account.create(
          email: 'alice@example.com',
          password: 'nouveaumotdepasse',
          consentGivenAt: DateTime(2026, 11, 21),
        ),
      );

      expect(second, premier, reason: 'même patient, même ligne');
      expect(await repo.loadReadings(second), hasLength(1));
      expect((await repo.loadAccount())!.matches('nouveaumotdepasse'), isTrue);
    });
  });
}
