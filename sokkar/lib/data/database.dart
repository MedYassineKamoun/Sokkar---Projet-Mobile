import 'package:drift/drift.dart';

import 'db_executor.dart';

part 'database.g.dart';

/// Base locale de Sokkar.
///
/// Tout reste sur l'appareil : il n'y a pas de serveur. Les tables sont
/// quand même reliées entre elles comme elles le seraient côté serveur, de
/// façon qu'une synchronisation un jour ne demande pas de tout refaire.
///
/// Les lignes générées portent le suffixe `Row` : `MealRow` est ce que la
/// base rend, `Meal` est le modèle que le reste de l'application manipule.
/// Les deux ne doivent pas se confondre — c'est le dépôt qui traduit.

/// Le compte du patient.
///
/// L'application est mono-utilisateur en pratique, mais le compte est une
/// table et non une ligne figée : tout le reste y est rattaché par une clé
/// étrangère, et effacer le compte efface ses données en cascade — ce que
/// demande l'écran « effacer mes données ».
@DataClassName('AccountRow')
class Accounts extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Normalisé en minuscules à l'écriture.
  TextColumn get email => text().unique()();

  /// Identité du patient (section 7). Vide par défaut : les comptes créés
  /// avant la version 2 du schéma n'en ont pas, et l'application doit
  /// continuer de fonctionner sans.
  TextColumn get firstName => text().withDefault(const Constant(''))();
  TextColumn get lastName => text().withDefault(const Constant(''))();

  /// SHA-256 du sel et du mot de passe. Jamais le mot de passe lui-même.
  TextColumn get passwordHash => text()();
  TextColumn get salt => text()();

  DateTimeColumn get consentGivenAt => dateTime()();
}

/// Le profil clinique, séparé du compte : il change souvent, le compte non.
@DataClassName('ProfileRow')
class Profiles extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get accountId =>
      integer().references(Accounts, #id, onDelete: KeyAction.cascade)();

  TextColumn get diabetesType => text()();
  IntColumn get age => integer()();

  /// `unspecified` tant que le patient n'a pas répondu.
  TextColumn get sex => text().withDefault(const Constant('unspecified'))();
  RealColumn get weightKg => real()();
  RealColumn get heightCm => real()();
  TextColumn get treatment => text()();
  TextColumn get insulinDelivery => text()();

  /// Liste JSON. Une table d'aliments exclus serait plus pure, mais on ne
  /// fait jamais de requête dessus : c'est une poignée de mots lus en bloc.
  TextColumn get excludedFoods => text().withDefault(const Constant('[]'))();

  TextColumn get activityLevel => text().nullable()();
  TextColumn get preferredUnit => text()();
}

@DataClassName('ReadingRow')
class GlucoseReadings extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get accountId =>
      integer().references(Accounts, #id, onDelete: KeyAction.cascade)();

  /// Toujours en mg/dL : c'est l'unité des seuils de sécurité. L'unité de
  /// saisie est conservée à côté, pour réafficher ce que le patient a tapé.
  RealColumn get mgPerDl => real()();
  TextColumn get enteredUnit => text()();
  TextColumn get moment => text()();
  DateTimeColumn get takenAt => dateTime()();
}

@DataClassName('MealRow')
class Meals extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get accountId =>
      integer().references(Accounts, #id, onDelete: KeyAction.cascade)();

  TextColumn get description => text()();
  TextColumn get label => text().nullable()();

  /// Nul tant que rien n'a été estimé. Toujours présenté comme approximatif.
  RealColumn get estimatedCarbsG => real().nullable()();

  DateTimeColumn get eatenAt => dateTime()();
}

@DataClassName('ActivityRow')
class Activities extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get accountId =>
      integer().references(Accounts, #id, onDelete: KeyAction.cascade)();

  TextColumn get type => text()();
  IntColumn get durationMinutes => integer()();
  TextColumn get intensity => text()();
  RealColumn get glucoseBeforeMgPerDl => real().nullable()();
  DateTimeColumn get startedAt => dateTime()();
}

/// Une conversation avec l'agent.
///
/// Elle ne contient pas ses messages : ils sont dans leur propre table. La
/// liste des conversations doit pouvoir s'afficher sans charger un seul
/// message, et un message qui arrive ne doit pas réécrire la conversation
/// entière.
@DataClassName('ConversationRow')
class Conversations extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get accountId =>
      integer().references(Accounts, #id, onDelete: KeyAction.cascade)();

  /// Tiré de la première question du patient, modifiable ensuite.
  TextColumn get title => text()();

  DateTimeColumn get createdAt => dateTime()();

  /// Date du dernier message. C'est elle qui trie la liste. La recalculer
  /// avec un MAX(sentAt) par conversation coûterait une requête par ligne.
  DateTimeColumn get updatedAt => dateTime()();
}

/// Un message. Ajouté, jamais modifié.
@DataClassName('MessageRow')
class Messages extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get conversationId =>
      integer().references(Conversations, #id, onDelete: KeyAction.cascade)();

  /// « patient » ou « agent ».
  TextColumn get role => text()();

  /// Nommée `content` et non `text` : dans une table drift, `text()` est le
  /// constructeur de colonne, et une colonne qui s'appelle `text` masque la
  /// méthode qui sert à la déclarer.
  TextColumn get content => text()();

  DateTimeColumn get sentAt => dateTime()();

  /// Vrai quand le message vient des règles codées et non du modèle.
  BoolColumn get isSafetyAlert =>
      boolean().withDefault(const Constant(false))();

  /// Mention discrète sous la réponse, par exemple le motif d'un repli.
  TextColumn get notice => text().nullable()();
}

@DriftDatabase(
  tables: <Type>[
    Accounts,
    Profiles,
    GlucoseReadings,
    Meals,
    Activities,
    Conversations,
    Messages,
  ],
)
class SokkarDatabase extends _$SokkarDatabase {
  SokkarDatabase([QueryExecutor? executor])
      : super(executor ?? openSokkarDatabase());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          // Deux messages d'une même conversation peuvent porter la même
          // seconde. L'index les ordonne par id en second critère, sinon
          // question et réponse pourraient s'inverser à l'affichage.
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_messages_conversation '
            'ON messages (conversation_id, sent_at, id)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_conversations_recentes '
            'ON conversations (account_id, updated_at DESC)',
          );
        },
        // Version 2 : l'identité du patient et son sexe.
        //
        // Les trois colonnes ont une valeur par défaut, donc les lignes
        // déjà écrites restent valides : un patient qui met l'application
        // à jour garde son compte et son journal, avec un nom vide qu'il
        // pourra remplir.
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(accounts, accounts.firstName);
            await m.addColumn(accounts, accounts.lastName);
            await m.addColumn(profiles, profiles.sex);
          }
        },
        beforeOpen: (details) async {
          // SQLite n'applique pas les clés étrangères par défaut : sans
          // cela, « ON DELETE CASCADE » ne ferait rien.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
