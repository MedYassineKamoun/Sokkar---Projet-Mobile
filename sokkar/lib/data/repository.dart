import 'dart:convert';

import 'package:drift/drift.dart';

import '../models/account.dart';
import '../models/activity.dart';
import '../models/chat_message.dart';
import '../models/glucose_reading.dart';
import '../models/meal.dart';
import '../models/patient_profile.dart';
import '../services/glucose_units.dart';
import 'database.dart';

/// Tout ce que l'application demande à la base.
///
/// Les écrans ne voient jamais une ligne de base : ils voient `Meal`,
/// `GlucoseReading`, `ChatMessage`. C'est ici, et seulement ici, que l'on
/// traduit. Si le stockage change encore un jour, c'est ce fichier qui
/// change, pas les écrans.
class SokkarRepository {
  SokkarRepository(this._db);

  final SokkarDatabase _db;

  Future<void> close() => _db.close();

  // --------------------------------------------------------------- compte

  Future<Account?> loadAccount() async {
    final row = await (_db.select(_db.accounts)..limit(1)).getSingleOrNull();
    return row == null ? null : _toAccount(row);
  }

  /// L'identifiant du compte unique, ou `null` s'il n'y en a pas encore.
  Future<int?> accountId() async {
    final row = await (_db.select(_db.accounts)..limit(1)).getSingleOrNull();
    return row?.id;
  }

  /// Enregistre le compte de l'appareil.
  ///
  /// Sokkar garde **un seul compte par appareil** : `accountId` prend la
  /// première ligne, et la connexion se fait contre celle-là.
  ///
  /// Le point délicat est l'inscription avec une autre adresse. Garder la
  /// même ligne reviendrait à changer d'identité en conservant le journal :
  /// le nouveau patient hériterait des glycémies, des repas et des
  /// conversations du précédent. Sur une application de diabète ce n'est
  /// pas un détail — l'agent lit ce journal pour conseiller, et il
  /// conseillerait à partir des mesures de quelqu'un d'autre.
  ///
  /// Une adresse différente est donc un autre patient : l'ancien compte est
  /// effacé, et la cascade emporte tout ce qui s'y rattachait. La même
  /// adresse reste une mise à jour en place — on garde l'historique, ce qui
  /// est bien ce qu'on veut pour un changement de mot de passe.
  Future<int> saveAccount(Account account) async {
    final existant =
        await (_db.select(_db.accounts)..limit(1)).getSingleOrNull();

    if (existant != null && existant.email != account.email) {
      await eraseEverything();
    }

    final memePatient = existant != null && existant.email == account.email;
    final valeurs = AccountsCompanion(
      id: memePatient ? Value(existant.id) : const Value.absent(),
      email: Value(account.email),
      firstName: Value(account.firstName),
      lastName: Value(account.lastName),
      passwordHash: Value(account.passwordHash),
      salt: Value(account.salt),
      consentGivenAt: Value(account.consentGivenAt),
    );
    if (!memePatient) {
      return _db.into(_db.accounts).insert(valeurs);
    }
    await _db.update(_db.accounts).replace(valeurs);
    return existant.id;
  }

  /// Efface le compte, donc tout le reste : les clés étrangères sont en
  /// cascade, et `PRAGMA foreign_keys` est activé à chaque ouverture.
  Future<void> eraseEverything() async {
    await _db.delete(_db.accounts).go();
  }

  // --------------------------------------------------------------- profil

  Future<PatientProfile?> loadProfile(int accountId) async {
    final row = await (_db.select(_db.profiles)
          ..where((p) => p.accountId.equals(accountId))
          ..limit(1))
        .getSingleOrNull();
    return row == null ? null : _toProfile(row);
  }

  Future<void> saveProfile(int accountId, PatientProfile profile) async {
    final existant = await (_db.select(_db.profiles)
          ..where((p) => p.accountId.equals(accountId))
          ..limit(1))
        .getSingleOrNull();
    final valeurs = ProfilesCompanion(
      id: existant == null ? const Value.absent() : Value(existant.id),
      accountId: Value(accountId),
      diabetesType: Value(profile.diabetesType.name),
      age: Value(profile.age),
      sex: Value(profile.sex.name),
      weightKg: Value(profile.weightKg),
      heightCm: Value(profile.heightCm),
      treatment: Value(profile.treatment.name),
      insulinDelivery: Value(profile.insulinDelivery.name),
      excludedFoods: Value(jsonEncode(profile.excludedFoods)),
      activityLevel: Value(profile.activityLevel?.name),
      preferredUnit: Value(profile.preferredUnit.name),
    );
    if (existant == null) {
      await _db.into(_db.profiles).insert(valeurs);
    } else {
      await _db.update(_db.profiles).replace(valeurs);
    }
  }

  // -------------------------------------------------------------- journal

  Future<List<GlucoseReading>> loadReadings(int accountId) async {
    final rows = await (_db.select(_db.glucoseReadings)
          ..where((r) => r.accountId.equals(accountId))
          ..orderBy([
            (r) => OrderingTerm(
                  expression: r.takenAt,
                  mode: OrderingMode.desc,
                ),
            (r) => OrderingTerm(expression: r.id, mode: OrderingMode.desc),
          ]))
        .get();
    return rows.map(_toReading).toList();
  }

  Future<GlucoseReading> addReading(int accountId, GlucoseReading r) async {
    final id = await _db.into(_db.glucoseReadings).insert(
          GlucoseReadingsCompanion.insert(
            accountId: accountId,
            mgPerDl: r.mgPerDl,
            enteredUnit: r.enteredUnit.name,
            moment: r.moment.name,
            takenAt: r.takenAt,
          ),
        );
    return GlucoseReading(
      id: id,
      mgPerDl: r.mgPerDl,
      moment: r.moment,
      takenAt: r.takenAt,
      enteredUnit: r.enteredUnit,
    );
  }

  Future<void> removeReading(int id) async {
    await (_db.delete(_db.glucoseReadings)..where((r) => r.id.equals(id))).go();
  }

  Future<List<Meal>> loadMeals(int accountId) async {
    final rows = await (_db.select(_db.meals)
          ..where((m) => m.accountId.equals(accountId))
          ..orderBy([
            (m) => OrderingTerm(
                  expression: m.eatenAt,
                  mode: OrderingMode.desc,
                ),
            (m) => OrderingTerm(expression: m.id, mode: OrderingMode.desc),
          ]))
        .get();
    return rows.map(_toMeal).toList();
  }

  Future<Meal> addMeal(int accountId, Meal meal) async {
    final id = await _db.into(_db.meals).insert(
          MealsCompanion.insert(
            accountId: accountId,
            description: meal.description,
            label: Value(meal.label),
            estimatedCarbsG: Value(meal.estimatedCarbsG),
            eatenAt: meal.eatenAt,
          ),
        );
    return meal.copyWith(id: id);
  }

  Future<void> updateMealCarbs(int id, double carbsG) async {
    await (_db.update(_db.meals)..where((m) => m.id.equals(id)))
        .write(MealsCompanion(estimatedCarbsG: Value(carbsG)));
  }

  Future<List<Activity>> loadActivities(int accountId) async {
    final rows = await (_db.select(_db.activities)
          ..where((a) => a.accountId.equals(accountId))
          ..orderBy([
            (a) => OrderingTerm(
                  expression: a.startedAt,
                  mode: OrderingMode.desc,
                ),
            (a) => OrderingTerm(expression: a.id, mode: OrderingMode.desc),
          ]))
        .get();
    return rows.map(_toActivity).toList();
  }

  Future<void> addActivity(int accountId, Activity a) async {
    await _db.into(_db.activities).insert(
          ActivitiesCompanion.insert(
            accountId: accountId,
            type: a.type,
            durationMinutes: a.durationMinutes,
            intensity: a.intensity.name,
            glucoseBeforeMgPerDl: Value(a.glucoseBeforeMgPerDl),
            startedAt: a.startedAt,
          ),
        );
  }

  // -------------------------------------------------------- conversations

  /// La liste, sans charger un seul message : c'est tout l'intérêt d'avoir
  /// deux tables. Triée par date du dernier message.
  Future<List<ConversationSummary>> loadConversations(int accountId) async {
    final rows = await (_db.select(_db.conversations)
          ..where((c) => c.accountId.equals(accountId))
          ..orderBy([
            (c) => OrderingTerm(
                  expression: c.updatedAt,
                  mode: OrderingMode.desc,
                ),
          ]))
        .get();
    if (rows.isEmpty) {
      return <ConversationSummary>[];
    }

    // Un seul GROUP BY pour tous les compteurs, plutôt qu'une requête par
    // conversation.
    final compte = _db.messages.id.count();
    final comptes = <int, int>{};
    final q = _db.selectOnly(_db.messages)
      ..addColumns([_db.messages.conversationId, compte])
      ..groupBy([_db.messages.conversationId]);
    for (final ligne in await q.get()) {
      comptes[ligne.read(_db.messages.conversationId)!] =
          ligne.read(compte) ?? 0;
    }

    return rows
        .map(
          (c) => ConversationSummary(
            id: c.id,
            title: c.title,
            createdAt: c.createdAt,
            updatedAt: c.updatedAt,
            messageCount: comptes[c.id] ?? 0,
          ),
        )
        .toList();
  }

  Future<int> createConversation(int accountId, {required String title}) {
    final now = DateTime.now();
    return _db.into(_db.conversations).insert(
          ConversationsCompanion.insert(
            accountId: accountId,
            title: title,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> renameConversation(int id, String title) async {
    await (_db.update(_db.conversations)..where((c) => c.id.equals(id)))
        .write(ConversationsCompanion(title: Value(title)));
  }

  Future<void> deleteConversation(int id) async {
    // Les messages partent avec, par la clé étrangère en cascade.
    await (_db.delete(_db.conversations)..where((c) => c.id.equals(id))).go();
  }

  /// Les messages d'une conversation, dans l'ordre.
  ///
  /// Le tri porte sur la date **puis** l'identifiant : deux messages peuvent
  /// tomber sur la même seconde, et une question affichée après sa réponse
  /// serait incompréhensible.
  Future<List<ChatMessage>> loadMessages(int conversationId) async {
    final rows = await (_db.select(_db.messages)
          ..where((m) => m.conversationId.equals(conversationId))
          ..orderBy([
            (m) => OrderingTerm(expression: m.sentAt),
            (m) => OrderingTerm(expression: m.id),
          ]))
        .get();
    return rows.map(_toMessage).toList();
  }

  /// Ajoute un message et avance la date de la conversation.
  ///
  /// Les deux écritures sont dans une transaction : une conversation dont
  /// la date ne suit pas ses messages remonterait mal dans la liste.
  Future<void> addMessage(int conversationId, ChatMessage message) async {
    await _db.transaction(() async {
      await _db.into(_db.messages).insert(
            MessagesCompanion.insert(
              conversationId: conversationId,
              role: message.role.name,
              content: message.text,
              sentAt: message.sentAt,
              isSafetyAlert: Value(message.isSafetyAlert),
              notice: Value(message.notice),
            ),
          );
      await (_db.update(_db.conversations)
            ..where((c) => c.id.equals(conversationId)))
          .write(ConversationsCompanion(updatedAt: Value(message.sentAt)));
    });
  }

  // ----------------------------------------------------------- traduction

  static Account _toAccount(AccountRow r) => Account(
        email: r.email,
        firstName: r.firstName,
        lastName: r.lastName,
        passwordHash: r.passwordHash,
        salt: r.salt,
        consentGivenAt: r.consentGivenAt,
      );

  static PatientProfile _toProfile(ProfileRow r) => PatientProfile(
        diabetesType: DiabetesType.values.firstWhere(
          (d) => d.name == r.diabetesType,
          orElse: () => DiabetesType.type2,
        ),
        age: r.age,
        sex: Sex.fromName(r.sex),
        weightKg: r.weightKg,
        heightCm: r.heightCm,
        treatment: Treatment.values.firstWhere(
          (t) => t.name == r.treatment,
          orElse: () => Treatment.none,
        ),
        insulinDelivery: InsulinDelivery.fromName(r.insulinDelivery),
        excludedFoods: (jsonDecode(r.excludedFoods) as List<Object?>)
            .whereType<String>()
            .toList(),
        activityLevel: r.activityLevel == null
            ? null
            : ActivityLevel.values.firstWhere(
                (a) => a.name == r.activityLevel,
                orElse: () => ActivityLevel.moderate,
              ),
        preferredUnit: GlucoseUnit.fromName(r.preferredUnit),
      );

  static GlucoseReading _toReading(ReadingRow r) => GlucoseReading(
        id: r.id,
        mgPerDl: r.mgPerDl,
        moment: MeasurementMoment.fromName(r.moment),
        takenAt: r.takenAt,
        enteredUnit: GlucoseUnit.fromName(r.enteredUnit),
      );

  static Meal _toMeal(MealRow r) => Meal(
        id: r.id,
        description: r.description,
        eatenAt: r.eatenAt,
        label: r.label,
        estimatedCarbsG: r.estimatedCarbsG,
      );

  static Activity _toActivity(ActivityRow r) => Activity(
        type: r.type,
        durationMinutes: r.durationMinutes,
        intensity: ActivityIntensity.fromName(r.intensity),
        startedAt: r.startedAt,
        glucoseBeforeMgPerDl: r.glucoseBeforeMgPerDl,
      );

  static ChatMessage _toMessage(MessageRow r) => ChatMessage(
        role: ChatRole.fromName(r.role),
        text: r.content,
        sentAt: r.sentAt,
        isSafetyAlert: r.isSafetyAlert,
        notice: r.notice,
      );
}

/// Une conversation telle qu'elle apparaît dans la liste : ses métadonnées,
/// pas ses messages.
class ConversationSummary {
  const ConversationSummary({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.messageCount,
  });

  final int id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int messageCount;
}
