import 'package:flutter/widgets.dart';

import '../models/account.dart';
import '../models/activity.dart';
import '../models/chat_message.dart';
import '../models/glucose_reading.dart';
import '../models/meal.dart';
import '../models/patient_profile.dart';
import '../services/agent_service.dart';
import '../services/gemini_agent.dart';
import '../services/glucose_units.dart';
import '../services/safety_rules.dart';
import 'food_repository.dart';
import 'local_store.dart';

/// État de l'application, entièrement local.
///
/// Remplace ce que Firestore aurait fait : une source unique de vérité, que
/// les écrans écoutent et qui écrit sur l'appareil à chaque changement.
class AppState extends ChangeNotifier {
  AppState._(this._store, this._foods, this._agent);

  final LocalStore _store;
  final FoodRepository _foods;
  final SokkarAgent _agent;

  Account? _account;
  PatientProfile? _profile;
  List<GlucoseReading> _readings = <GlucoseReading>[];
  List<Meal> _meals = <Meal>[];
  List<Activity> _activities = <Activity>[];
  List<ChatMessage> _chat = <ChatMessage>[];
  bool _remindersEnabled = false;
  bool _signedIn = false;

  static Future<AppState> load() async {
    final store = await LocalStore.open();
    final foods = await FoodRepository.load();
    final state = AppState._(store, foods, SokkarAgent());
    state._restore();
    return state;
  }

  void _restore() {
    final account = _store.readObject(LocalStore.keyAccount);
    if (account != null) {
      _account = Account.fromJson(account);
    }
    final profile = _store.readObject(LocalStore.keyProfile);
    if (profile != null) {
      _profile = PatientProfile.fromJson(profile);
    }
    _readings = _store
        .readList(LocalStore.keyReadings)
        .map(GlucoseReading.fromJson)
        .toList()
      ..sort((a, b) => b.takenAt.compareTo(a.takenAt));
    _meals = _store.readList(LocalStore.keyMeals).map(Meal.fromJson).toList()
      ..sort((a, b) => b.eatenAt.compareTo(a.eatenAt));
    _activities = _store
        .readList(LocalStore.keyActivities)
        .map(Activity.fromJson)
        .toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    _chat =
        _store.readList(LocalStore.keyChat).map(ChatMessage.fromJson).toList();

    final settings = _store.readObject(LocalStore.keySettings);
    _remindersEnabled = settings?['rappels'] as bool? ?? false;

    // La session reste ouverte tant que le patient ne se déconnecte pas :
    // l'écran de connexion viendra avec le reste des écrans.
    _signedIn = _account != null;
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
  List<ChatMessage> get chat => List<ChatMessage>.unmodifiable(_chat);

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
    _account = Account.create(
      email: email,
      password: password,
      consentGivenAt: DateTime.now(),
    );
    _signedIn = true;
    await _store.write(LocalStore.keyAccount, _account!.toJson());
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
      _signedIn = true;
      notifyListeners();
    }
    return ok;
  }

  void signOut() {
    _signedIn = false;
    notifyListeners();
  }

  // --- Profil (F2) ---

  Future<void> saveProfile(PatientProfile profile) async {
    _profile = profile;
    await _store.write(LocalStore.keyProfile, profile.toJson());
    notifyListeners();
  }

  Future<void> setUnit(GlucoseUnit unit) async {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    await saveProfile(profile.copyWith(preferredUnit: unit));
  }

  Future<void> setReminders({required bool enabled}) async {
    _remindersEnabled = enabled;
    await _store.write(
      LocalStore.keySettings,
      <String, Object?>{'rappels': enabled},
    );
    notifyListeners();
  }

  // --- Journal (F8, F9, F4) ---

  Future<void> addReading(GlucoseReading reading) async {
    _readings = <GlucoseReading>[reading, ..._readings]
      ..sort((a, b) => b.takenAt.compareTo(a.takenAt));
    await _persistReadings();
    notifyListeners();
  }

  Future<void> removeReading(GlucoseReading reading) async {
    _readings = _readings.where((r) => r != reading).toList();
    await _persistReadings();
    notifyListeners();
  }

  Future<void> addMeal(Meal meal) async {
    _meals = <Meal>[meal, ..._meals]
      ..sort((a, b) => b.eatenAt.compareTo(a.eatenAt));
    await _store.write(
      LocalStore.keyMeals,
      _meals.map((m) => m.toJson()).toList(),
    );
    notifyListeners();
  }

  /// Corriger une estimation, comme le prévoit F4.
  Future<void> updateMealCarbs(Meal meal, double carbsG) async {
    final index = _meals.indexOf(meal);
    if (index == -1) {
      return;
    }
    _meals[index] = meal.copyWith(estimatedCarbsG: carbsG);
    await _store.write(
      LocalStore.keyMeals,
      _meals.map((m) => m.toJson()).toList(),
    );
    notifyListeners();
  }

  Future<void> addActivity(Activity activity) async {
    _activities = <Activity>[activity, ..._activities]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    await _store.write(
      LocalStore.keyActivities,
      _activities.map((a) => a.toJson()).toList(),
    );
    notifyListeners();
  }

  Future<void> _persistReadings() => _store.write(
        LocalStore.keyReadings,
        _readings.map((r) => r.toJson()).toList(),
      );

  // --- Chat (F3) ---

  /// Envoie une question à l'agent.
  ///
  /// Le contrôle de sécurité passe AVANT l'agent : si une alerte est levée,
  /// aucune requête n'est envoyée au modèle (section 8).
  Future<SafetyAlert?> sendMessage(String text) async {
    final profile = _profile;
    final trimmed = text.trim();
    if (profile == null || trimmed.isEmpty) {
      return null;
    }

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
        history: _chat.length <= 10
            ? _chat
            : _chat.sublist(_chat.length - 10),
        foods: _foods,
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

  Future<void> _appendChat(ChatMessage message) async {
    _chat = <ChatMessage>[..._chat, message];
    // On garde les 100 derniers messages : au-delà, le stockage local gonfle
    // pour rien.
    if (_chat.length > 100) {
      _chat = _chat.sublist(_chat.length - 100);
    }
    await _store.write(
      LocalStore.keyChat,
      _chat.map((m) => m.toJson()).toList(),
    );
    notifyListeners();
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
  Future<void> eraseEverything() async {
    await _store.clearAll();
    _account = null;
    _profile = null;
    _readings = <GlucoseReading>[];
    _meals = <Meal>[];
    _activities = <Activity>[];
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
