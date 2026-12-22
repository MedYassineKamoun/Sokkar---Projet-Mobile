import 'dart:async';
import 'package:flutter/widgets.dart';

import '../models/account.dart';
import '../models/activity.dart';
import '../models/chat_message.dart';
import '../models/glucose_reading.dart';
import '../models/meal.dart';
import '../models/patient_profile.dart';
import '../services/agent_service.dart';
import '../services/cloud_service.dart';
import '../services/gemini_agent.dart';
import '../services/reminders.dart';
import '../services/glucose_units.dart';
import '../services/safety_rules.dart';
import 'database.dart';
import 'demo_data.dart';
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
  AppState._(
      this._store, this._repository, this._foods, this._agent, this._reminders);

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
    final state =
        AppState._(store, repository, foods, SokkarAgent(), Reminders());

    // Reprise des données de l'ancienne version, une seule fois.
    await LegacyMigration.run(store, repository);
    await state._restore();
    await state.installeLaDemonstration();
    return state;
  }

  /// Met le compte de démonstration sur un appareil encore vierge.
  ///
  /// Appelée au démarrage : à la toute première ouverture, l'application
  /// contient déjà un patient complet, auquel on se connecte comme à
  /// n'importe quel compte. Rien d'autre ne le distingue.
  ///
  /// Ne fait rien dès qu'un compte existe, quel qu'il soit — elle ne
  /// remplace jamais un patient réel, et ne se rejoue pas à chaque
  /// démarrage.
  ///
  /// La session reste fermée : `deconnecte` est écrit *avant* le
  /// chargement, dont le `_restore` final relit les réglages. Sans cela
  /// l'application s'ouvrirait directement sur le journal du patient
  /// fictif, sans jamais montrer l'écran de connexion.
  @visibleForTesting
  Future<bool> installeLaDemonstration() async {
    if (_account != null) {
      return false;
    }
    _accountId = await _repository.saveAccount(
      Account.create(
        email: JeuDeDemonstration.email,
        password: JeuDeDemonstration.motDePasse,
        firstName: JeuDeDemonstration.prenom,
        lastName: JeuDeDemonstration.nom,
        consentGivenAt: DateTime.now(),
      ),
    );
    _account = await _repository.loadAccount();
    await _ecrisReglage(<String, Object?>{'deconnecte': true});
    await chargerJeuDeDemonstration();
    return true;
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
      // Le chat s'ouvre sur une conversation neuve, jamais sur la
      // dernière : on arrive avec une question du moment, pas pour
      // reprendre celle d'avant-hier. Les anciennes restent à portée de
      // main dans « Mes conversations ».
      _conversationId = null;
      _chat = <ChatMessage>[];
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

  List<Meal> get todayMeals =>
      _meals.where((m) => _isToday(m.eatenAt)).toList();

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
    String firstName = '',
    String lastName = '',
  }) async {
    final account = Account.create(
      email: email,
      password: password,
      firstName: firstName,
      lastName: lastName,
      consentGivenAt: DateTime.now(),
    );
    final precedent = _account;
    final autrePatient = precedent != null && precedent.email != account.email;

    _accountId = await _repository.saveAccount(account);
    _account = account;

    // Une autre adresse, c'est un autre patient : le dépôt vient d'effacer
    // le compte précédent et tout son journal. L'état en mémoire en garde
    // encore une copie, qu'il faut jeter — sinon le nouveau patient verrait
    // les glycémies du précédent jusqu'au prochain démarrage.
    if (autrePatient) {
      _oublieLeJournalEnMemoire();
    }

    // Le compte de démonstration arrive rempli : c'est tout son intérêt.
    // Avant d'ouvrir la session, pour que l'application n'apparaisse
    // jamais à moitié remplie — sinon on verrait le questionnaire vide le
    // temps du chargement, puis l'accueil surgir tout seul.
    if (account.email == JeuDeDemonstration.email) {
      await chargerJeuDeDemonstration();
    }

    await _ecrisReglage(<String, Object?>{'deconnecte': false});
    _signedIn = true;
    notifyListeners();
    if (miroirAutorise(account.email)) {
      unawaited(CloudService.connecte(account.email, password));
    }
  }

  /// `true` si ce compte a le droit d'avoir un miroir Firebase.
  ///
  /// Le compte de démonstration n'en a pas : il est identique sur tous les
  /// appareils et son adresse n'appartient à personne, donc le premier à
  /// se connecter prendrait l'adresse chez Firebase pour tous les autres.
  /// `Account.create` met déjà l'adresse en minuscules ; la comparaison le
  /// refait pour ne pas dépendre de cet ordre.
  @visibleForTesting
  static bool miroirAutorise(String email) =>
      email.trim().toLowerCase() != JeuDeDemonstration.email;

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
      if (miroirAutorise(account.email)) {
        unawaited(CloudService.connecte(account.email, password));
      }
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
    unawaited(CloudService.signOut());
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
    unawaited(CloudService.saveProfile(profile.toJson()));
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
    unawaited(CloudService.erase());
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

  // --- Démonstration ---

  /// Vrai quand le patient n'a encore rien noté.
  ///
  /// Conditionne l'offre de charger le jeu de démonstration : elle ne doit
  /// apparaître que sur un journal vierge.
  bool get journalVide =>
      _readings.isEmpty && _meals.isEmpty && _activities.isEmpty;

  /// Remplit le journal avec le patient fictif de [JeuDeDemonstration].
  ///
  /// Rend `false` sans rien faire si le journal n'est pas vide : ce
  /// chargement ne doit jamais pouvoir écraser les données d'un vrai
  /// patient, même si l'interface laissait passer le bouton.
  ///
  /// Les glucides des repas et les réponses du chat ne sont pas recopiés
  /// d'une liste : ils sont produits ici par l'agent local et par les
  /// règles de sécurité, c'est-à-dire par le code que l'application exécute
  /// pour de vrai. Un historique fabriqué à la main montrerait des réponses
  /// que Sokkar ne sait pas donner.
  Future<bool> chargerJeuDeDemonstration() async {
    final id = _accountId;
    if (id == null || !journalVide) {
      return false;
    }
    final maintenant = DateTime.now();
    const agent = LocalAgent();

    await saveProfile(JeuDeDemonstration.profil);

    for (final mesure in JeuDeDemonstration.mesures(maintenant)) {
      await _repository.addReading(id, mesure);
    }
    for (final activite in JeuDeDemonstration.activites(maintenant)) {
      await _repository.addActivity(id, activite);
    }

    // Les glucides sont calculés comme le fait la feuille de saisie :
    // glucides pour 100 g du produit réel, ramenés à la portion. Aucun
    // chiffre n'est écrit à la main, et un repas dont les aliments ne sont
    // pas dans la base reste sans estimation — ce que l'application
    // affiche très bien.
    for (final repas in JeuDeDemonstration.repas(maintenant)) {
      await _repository.addMeal(
        id,
        repas.copyWith(estimatedCarbsG: _glucidesDe(repas.description)),
      );
    }

    final mesures = await _repository.loadReadings(id);
    GlucoseReading? derniereAvant(DateTime instant) {
      final avant = mesures.where((m) => !m.takenAt.isAfter(instant));
      if (avant.isEmpty) {
        return null;
      }
      return avant.reduce((a, b) => a.takenAt.isAfter(b.takenAt) ? a : b);
    }

    for (final c in JeuDeDemonstration.conversations) {
      // Ramenée dans le passé, et non sautée. Chargé à huit heures du
      // matin, le jeu plaçait une conversation « aujourd'hui à 14 h »
      // dans le futur et la laissait tomber : l'historique du chat
      // perdait un échange selon l'heure de la démonstration.
      final prevu = DateTime(maintenant.year, maintenant.month, maintenant.day)
          .subtract(Duration(days: c.recul))
          .add(Duration(hours: c.heure));
      final quand = prevu.isAfter(maintenant)
          ? maintenant.subtract(const Duration(hours: 2))
          : prevu;
      final conversationId =
          await _repository.createConversation(id, title: c.titre);
      await _repository.addMessage(
        conversationId,
        ChatMessage(
          role: ChatRole.patient,
          text: c.question,
          sentAt: quand,
        ),
      );
      final reponse = await agent.ask(
        c.question,
        AgentContext(
          profile: JeuDeDemonstration.profil,
          readings: mesures,
          foods: _foods,
        ),
      );
      await _repository.addMessage(
        conversationId,
        ChatMessage(
          role: ChatRole.agent,
          text: reponse.text,
          sentAt: quand.add(const Duration(seconds: 4)),
        ),
      );
    }

    // La conversation du jour de l'hypoglycémie. Ici la réponse ne vient
    // pas de l'agent : les règles de sécurité s'interposent avant lui, et
    // c'est précisément ce que cette conversation doit montrer.
    const alerte = JeuDeDemonstration.conversationAlerte;
    final quandAlerte = DateTime(
            maintenant.year, maintenant.month, maintenant.day)
        .subtract(const Duration(days: JeuDeDemonstration.reculHypoglycemie))
        .add(Duration(hours: alerte.heure, minutes: alerte.minute));
    final conversationId =
        await _repository.createConversation(id, title: alerte.titre);
    await _repository.addMessage(
      conversationId,
      ChatMessage(
        role: ChatRole.patient,
        text: alerte.question,
        sentAt: quandAlerte,
      ),
    );
    final verdict = SafetyRules.check(
      profile: JeuDeDemonstration.profil,
      reading: derniereAvant(quandAlerte),
      symptoms: detectSymptoms(alerte.question),
    );
    await _repository.addMessage(
      conversationId,
      ChatMessage(
        role: ChatRole.agent,
        text: verdict.message,
        sentAt: quandAlerte.add(const Duration(seconds: 1)),
        isSafetyAlert: true,
      ),
    );

    await _restore();
    return true;
  }

  /// Les glucides d'un repas du jeu de démonstration, ou `null`.
  ///
  /// Même calcul que la feuille de saisie : `glucides100g × grammes / 100`,
  /// sur le produit réel trouvé dans la base. Rend `null` dès qu'un aliment
  /// manque, plutôt qu'un total amputé qui passerait pour complet.
  double? _glucidesDe(String description) {
    final portions = JeuDeDemonstration.portionsDe[description];
    if (portions == null) {
      return null;
    }
    var total = 0.0;
    for (final p in portions) {
      final trouve = _foods.search(p.aliment, limit: 1);
      if (trouve.isEmpty) {
        return null;
      }
      total += trouve.first.carbs100g * p.grammes / 100;
    }
    return total.roundToDouble();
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
