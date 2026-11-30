import 'package:flutter/widgets.dart';

import '../models/account.dart';
import '../models/activity.dart';
import '../models/chat_message.dart';
import '../models/glucose_reading.dart';
import '../models/meal.dart';
import '../models/patient_profile.dart';
import '../services/agent_service.dart';
import '../services/gemini_agent.dart';
import '../services/reminders.dart';
import '../services/glucose_units.dart';
import '../services/safety_rules.dart';
import 'database.dart';
import 'food_repository.dart';
import 'journal_tools.dart';
import 'local_store.dart';
import 'migration.dart';
import 'repository.dart';

/// État de l'application.
///
/// Source unique de vérité que les écrans écoutent. Les données du patient
/// vivent dans SQLite ; `shared_preferences` ne garde plus que les
/// préférences d'affichage, ce qui est sa place.
class AppState extends ChangeNotifier {
  AppState._(this._store, this._repository, this._foods, this._agent,
      this._reminders);

  final LocalStore _store;
  final SokkarRepository _repository;
  final FoodRepository _foods;
  final SokkarAgent _agent;
  final Reminders _reminders;

  int? _accountId;
  Account? _account;
  PatientProfile? _profile;
  List<GlucoseReading> _readings = <GlucoseReading>[];
  List<Meal> _meals = <Meal>[];
  List<Activity> _activities = <Activity>[];

  List<ConversationSummary> _conversations = <ConversationSummary>[];
  int? _conversationId;
  List<ChatMessage> _chat = <ChatMessage>[];

  bool _remindersEnabled = false;
  bool _signedIn = false;

  static Future<AppState> load() async {
    final store = await LocalStore.open();
    final repository = SokkarRepository(SokkarDatabase());
    final foods = await FoodRepository.load();
    final state = AppState._(
        store, repository, foods, SokkarAgent(), Reminders());

    // Reprise des données de l'ancienne version, une seule fois.
    await LegacyMigration.run(store, repository);
    await state._restore();
    return state;
  }

  /// Pour les tests : un état sur une base fournie, sans reprise.
  @visibleForTesting
  static Future<AppState> forTesting({
    required LocalStore store,
    required SokkarRepository repository,
    required FoodRepository foods,
    SokkarAgent? agent,
    Reminders? reminders,
  }) async {
    final state = AppState._(
      store,
      repository,
      foods,
      agent ?? SokkarAgent(),
      reminders ?? Reminders(),
    );
    await state._restore();
    return state;
  }

  Future<void> _restore() async {
    _accountId = await _repository.accountId();
    _account = await _repository.loadAccount();

    final id = _accountId;
    if (id != null) {
      _profile = await _repository.loadProfile(id);
      _readings = await _repository.loadReadings(id);
      _meals = await _repository.loadMeals(id);
      _activities = await _repository.loadActivities(id);
      _conversations = await _repository.loadConversations(id);
      // On rouvre la dernière conversation : c'est celle que le patient
      // vient de quitter.
      if (_conversations.isNotEmpty) {
        await _openConversation(_conversations.first.id, notify: false);
      }
    }

    final settings = _store.readObject(LocalStore.keySettings);
    _remindersEnabled = settings?['rappels'] as bool? ?? false;
    // Une déconnexion voulue doit survivre à la fermeture de
    // l'application. Sans ce drapeau, « Se déconnecter » ne tenait que
    // jusqu'au prochain démarrage, qui rouvrait la session tout seul.
    _signedIn = _account != null && settings?['deconnecte'] != true;
    notifyListeners();
  }

  /// Écrit un réglage sans écraser les autres.
  ///
  /// Les réglages tiennent dans un seul objet JSON : y écrire une clé en
  /// remplaçant l'objet entier effacerait les voisines.
  Future<void> _ecrisReglage(Map<String, Object?> changement) async {
    final courant = Map<String, Object?>.from(
      _store.readObject(LocalStore.keySettings) ?? <String, Object?>{},
    );
    courant.addAll(changement);
    await _store.write(LocalStore.keySettings, courant);
  }

  /// Vide le journal gardé en mémoire, sans toucher à la base.
  void _oublieLeJournalEnMemoire() {
    _profile = null;
    _readings = <GlucoseReading>[];
    _meals = <Meal>[];
    _activities = <Activity>[];
    _conversations = <ConversationSummary>[];
    _conversationId = null;
    _chat = <ChatMessage>[];
  }

  // --- Lecture ---

  FoodRepository get foods => _foods;
  Account? get account => _account;
  PatientProfile? get profile => _profile;
  bool get hasAccount => _account != null;
  bool get hasProfile => _profile != null;
  bool get isSignedIn => _signedIn;
  bool get remindersEnabled => _remindersEnabled;
  bool get usesModel => _agent.usesModel;

  List<GlucoseReading> get readings => List<GlucoseReading>.unmodifiable(
        _readings,
      );
  List<Meal> get meals => List<Meal>.unmodifiable(_meals);
  List<Activity> get activities => List<Activity>.unmodifiable(_activities);

  /// Les messages de la conversation ouverte.
  List<ChatMessage> get chat => List<ChatMessage>.unmodifiable(_chat);

  /// Toutes les conversations, la plus récente d'abord.
  List<ConversationSummary> get conversations =>
      List<ConversationSummary>.unmodifiable(_conversations);

  int? get currentConversationId => _conversationId;

  ConversationSummary? get currentConversation {
    final id = _conversationId;
    if (id == null) {
      return null;
    }
    for (final c in _conversations) {
      if (c.id == id) {
        return c;
      }
    }
    return null;
  }

  GlucoseUnit get unit => _profile?.preferredUnit ?? GlucoseUnit.gPerL;

  GlucoseReading? get latestReading =>
      _readings.isEmpty ? null : _readings.first;

  /// Les 7 derniers jours, ce que l'agent reçoit (section 8).
  List<GlucoseReading> get readingsLast7Days {
    final limite = DateTime.now().subtract(const Duration(days: 7));
    return _readings.where((r) => r.takenAt.isAfter(limite)).toList();
  }

  List<Meal> get todayMeals => _meals.where((m) => _isToday(m.eatenAt)).toList();

  List<Activity> get todayActivities =>
      _activities.where((a) => _isToday(a.startedAt)).toList();

  List<GlucoseReading> get todayReadings =>
      _readings.where((r) => _isToday(r.takenAt)).toList();

  double? get averageLast7DaysMgPerDl {
    final list = readingsLast7Days;
    if (list.isEmpty) {
      return null;
    }
    return list.map((r) => r.mgPerDl).reduce((a, b) => a + b) / list.length;
  }

  static bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  // --- Compte (F1) ---

  Future<void> signUp({
    required String email,
    required String password,
  }) async {
    final account = Account.create(
      email: email,
      password: password,
      consentGivenAt: DateTime.now(),
    );
    final precedent = _account;
    final autrePatient =
        precedent != null && precedent.email != account.email;

    _accountId = await _repository.saveAccount(account);
    _account = account;

    // Une autre adresse, c'est un autre patient : le dépôt vient d'effacer
    // le compte précédent et tout son journal. L'état en mémoire en garde
    // encore une copie, qu'il faut jeter — sinon le nouveau patient verrait
    // les glycémies du précédent jusqu'au prochain démarrage.
    if (autrePatient) {
      _oublieLeJournalEnMemoire();
    }

    await _ecrisReglage(<String, Object?>{'deconnecte': false});
    _signedIn = true;
    notifyListeners();
  }

  /// `true` si l'e-mail et le mot de passe correspondent au compte local.
  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    final account = _account;
    if (account == null) {
      return false;
    }
    final ok = account.email == email.trim().toLowerCase() &&
        account.matches(password);
    if (ok) {
      await _ecrisReglage(<String, Object?>{'deconnecte': false});
      _signedIn = true;
      notifyListeners();
    }
    return ok;
  }

  /// Ferme la session, et retient que le patient l'a voulu.
  ///
  /// Les données restent en base : se déconnecter n'est pas effacer. C'est
  /// « Effacer mes données » qui supprime, et il le dit.
  Future<void> signOut() async {
    await _ecrisReglage(<String, Object?>{'deconnecte': true});
    _signedIn = false;
    notifyListeners();
  }

  // --- Profil (F2) ---

  Future<void> saveProfile(PatientProfile profile) async {
    final id = _accountId;
    if (id == null) {
      return;
    }
    await _repository.saveProfile(id, profile);
    _profile = profile;
    notifyListeners();
  }

  Future<void> setUnit(GlucoseUnit unit) async {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    await saveProfile(profile.copyWith(preferredUnit: unit));
  }

  /// Un rappel programmé est-il possible ici ? Faux dans un navigateur.
  bool get remindersSupported => Reminders.supportes;

  /// Active ou coupe les rappels quotidiens (F10).
  ///
  /// Préférence d'affichage, pas une donnée de santé : elle reste dans
  /// `shared_preferences`.
  ///
  /// Rend `false` si l'activation n'a pas abouti — plateforme incapable de
  /// programmer, ou autorisation refusée. L'interrupteur doit alors revenir
  /// en arrière : le laisser allumé promettrait des rappels qui n'arriveront
  /// jamais.
  Future<bool> setReminders({required bool enabled}) async {
    if (enabled) {
      final ok = await _reminders.activer();
      if (!ok) {
        return false;
      }
    } else {
      await _reminders.desactiver();
    }
    _remindersEnabled = enabled;
    await _ecrisReglage(<String, Object?>{'rappels': enabled});
    notifyListeners();
    return true;
  }

  // --- Journal (F8, F9, F4) ---

  Future<void> addReading(GlucoseReading reading) async {
    final id = _accountId;
    if (id == null) {
      return;
    }
    final enregistree = await _repository.addReading(id, reading);
    _readings = <GlucoseReading>[enregistree, ..._readings]
      ..sort((a, b) => b.takenAt.compareTo(a.takenAt));
    notifyListeners();
  }

  Future<void> removeReading(GlucoseReading reading) async {
    final rowId = reading.id;
    if (rowId == null) {
      return;
    }
    await _repository.removeReading(rowId);
    _readings = _readings.where((r) => r.id != rowId).toList();
    notifyListeners();
  }

  Future<void> addMeal(Meal meal) async {
    final id = _accountId;
    if (id == null) {
      return;
    }
    final enregistre = await _repository.addMeal(id, meal);
    _meals = <Meal>[enregistre, ..._meals]
      ..sort((a, b) => b.eatenAt.compareTo(a.eatenAt));
    notifyListeners();
  }

  /// Corriger une estimation, comme le prévoit F4.
  Future<void> updateMealCarbs(Meal meal, double carbsG) async {
    final rowId = meal.id;
    if (rowId == null) {
      return;
    }
    await _repository.updateMealCarbs(rowId, carbsG);
    _meals = _meals
        .map((m) => m.id == rowId ? m.copyWith(estimatedCarbsG: carbsG) : m)
        .toList();
    notifyListeners();
  }

  Future<void> addActivity(Activity activity) async {
    final id = _accountId;
    if (id == null) {
      return;
    }
    await _repository.addActivity(id, activity);
    _activities = <Activity>[activity, ..._activities]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    notifyListeners();
  }

  // --- Conversations (F3) ---

  /// Ouvre une conversation et charge ses messages.
  Future<void> openConversation(int id) => _openConversation(id);

  Future<void> _openConversation(int id, {bool notify = true}) async {
    _conversationId = id;
    _chat = await _repository.loadMessages(id);
    if (notify) {
      notifyListeners();
    }
  }

  /// Prépare une nouvelle conversation.
  ///
  /// Rien n'est écrit tout de suite : une conversation sans message n'a
  /// aucun intérêt et encombrerait la liste. Elle naît au premier message.
  void startNewConversation() {
    _conversationId = null;
    _chat = <ChatMessage>[];
    notifyListeners();
  }

  Future<void> renameConversation(int id, String title) async {
    final propre = title.trim();
    if (propre.isEmpty) {
      return;
    }
    await _repository.renameConversation(id, propre);
    await _reloadConversations();
  }

  Future<void> deleteConversation(int id) async {
    await _repository.deleteConversation(id);
    if (_conversationId == id) {
      _conversationId = null;
      _chat = <ChatMessage>[];
    }
    await _reloadConversations();
  }

  Future<void> _reloadConversations() async {
    final id = _accountId;
    if (id == null) {
      return;
    }
    _conversations = await _repository.loadConversations(id);
    notifyListeners();
  }

  // --- Chat (F3) ---

  /// Envoie une question à l'agent.
  ///
  /// Le contrôle de sécurité passe AVANT l'agent : si une alerte est levée,
  /// aucune requête n'est envoyée au modèle (section 8).
  Future<SafetyAlert?> sendMessage(String text) async {
    final profile = _profile;
    final accountId = _accountId;
    final trimmed = text.trim();
    if (profile == null || accountId == null || trimmed.isEmpty) {
      return null;
    }

    // La conversation naît ici, nommée d'après la question posée.
    _conversationId ??= await _repository.createConversation(
      accountId,
      title: LegacyMigration.shortTitle(trimmed),
    );

    await _appendChat(
      ChatMessage(
        role: ChatRole.patient,
        text: trimmed,
        sentAt: DateTime.now(),
      ),
    );

    final alert = SafetyRules.check(
      profile: profile,
      reading: latestReading,
      symptoms: detectSymptoms(trimmed),
    );

    if (alert.skipsAi) {
      await _appendChat(
        ChatMessage(
          role: ChatRole.agent,
          text: alert.message,
          sentAt: DateTime.now(),
          isSafetyAlert: true,
        ),
      );
      return alert;
    }

    final reply = await _agent.ask(
      trimmed,
      AgentContext(
        profile: profile,
        readings: readingsLast7Days,
        meals: _meals.take(5).toList(),
        activities: _activities.take(5).toList(),
        history: conversationMemory(_chat),
        foods: _foods,
        // L'agent consulte le journal lui-même, sur la période qu'il
        // choisit, au lieu de recevoir d'office sept jours de mesures.
        tools: RepositoryJournalTools(
          repository: _repository,
          accountId: accountId,
          unit: unit,
        ),
      ),
    );

    await _appendChat(
      ChatMessage(
        role: ChatRole.agent,
        text: reply.text,
        sentAt: DateTime.now(),
        notice: reply.notice,
      ),
    );

    if (reply.describesMeal && reply.mealDescription != null) {
      final now = DateTime.now();
      await addMeal(
        Meal(
          description: reply.mealDescription!,
          eatenAt: now,
          label: Meal.labelFromHour(now),
          estimatedCarbsG: reply.estimatedCarbsG,
        ),
      );
    }
    return null;
  }

  /// Ce que l'agent reçoit de la conversation en cours.
  ///
  /// Toute la conversation, et non plus les dix derniers messages : sans
  /// cela l'agent oubliait ce qu'on venait de lui dire. Mais la facture
  /// grandit à chaque tour, puisque l'historique est renvoyé en entier à
  /// chaque question. On s'arrête donc à [memoryBudget] caractères, en
  /// gardant les messages les plus récents et toujours des messages
  /// entiers — une phrase coupée en deux désoriente le modèle plus qu'elle
  /// ne l'aide.
  @visibleForTesting
  static const memoryBudget = 24000;

  @visibleForTesting
  static List<ChatMessage> conversationMemory(List<ChatMessage> messages) {
    var total = 0;
    final gardes = <ChatMessage>[];
    for (final message in messages.reversed) {
      total += message.text.length;
      if (total > memoryBudget && gardes.isNotEmpty) {
        break;
      }
      gardes.add(message);
    }
    return gardes.reversed.toList();
  }

  Future<void> _appendChat(ChatMessage message) async {
    final conversationId = _conversationId;
    if (conversationId == null) {
      return;
    }
    await _repository.addMessage(conversationId, message);
    _chat = <ChatMessage>[..._chat, message];
    await _reloadConversations();
  }

  /// Repérage de mots-clés de symptômes, volontairement large : mieux vaut
  /// une alerte de trop qu'une alerte manquée.
  @visibleForTesting
  static List<Symptom> detectSymptoms(String text) {
    final lower = FoodRepository.normalize(text);
    return <Symptom>[
      for (final symptom in Symptom.values)
        if (_symptomKeywords[symptom]!
            .any((k) => lower.contains(FoodRepository.normalize(k))))
          symptom,
    ];
  }

  static const _symptomKeywords = <Symptom, List<String>>{
    Symptom.confusion: <String>['confus', 'désorienté', 'je ne comprends plus'],
    Symptom.lossOfConsciousness: <String>[
      'perte de connaissance',
      'évanoui',
      'inconscient',
    ],
    Symptom.neededThirdPartyHelp: <String>[
      'aidé par quelqu',
      'on m’a aidé',
      'besoin d’aide',
    ],
    Symptom.vomiting: <String>['vomi', 'vomissement'],
    Symptom.abdominalPain: <String>['mal au ventre', 'douleur au ventre'],
    Symptom.breathingDifficulty: <String>[
      'du mal à respirer',
      'respire mal',
      'essoufflé',
    ],
    Symptom.fruityBreath: <String>['haleine fruitée', 'odeur de pomme'],
    Symptom.dizziness: <String>['vertige', 'étourdi', 'la tête qui tourne'],
    Symptom.sweating: <String>['sueur', 'je transpire'],
    Symptom.intenseThirst: <String>['très soif', 'soif intense'],
  };

  /// Efface toutes les données locales du patient.
  ///
  /// Une seule ligne suffit en base : les clés étrangères en cascade
  /// emportent profil, journal, conversations et messages.
  Future<void> eraseEverything() async {
    await _repository.eraseEverything();
    await _store.clearAll();
    _accountId = null;
    _account = null;
    _profile = null;
    _readings = <GlucoseReading>[];
    _meals = <Meal>[];
    _activities = <Activity>[];
    _conversations = <ConversationSummary>[];
    _conversationId = null;
    _chat = <ChatMessage>[];
    _remindersEnabled = false;
    _signedIn = false;
    notifyListeners();
  }
}

/// Donne accès à [AppState] depuis n'importe quel écran.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({required AppState state, required super.child, super.key})
      : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope?.notifier != null, 'AppScope manquant au-dessus de ce widget');
    return scope!.notifier!;
  }
}
