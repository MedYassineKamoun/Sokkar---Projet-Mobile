import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Stockage local, en remplacement de Firestore.
///
/// Tout est gardé sur l'appareil, sérialisé en JSON. `shared_preferences`
/// fonctionne sur Android, iOS, web et bureau, ce qui permet de tester
/// l'application sur Chrome et de la faire tourner sur téléphone sans changer
/// une ligne.
///
/// Le volume visé est modeste (un profil, quelques centaines de mesures). Si
/// le journal devient gros, c'est ici — et nulle part ailleurs — qu'il faudra
/// passer à une vraie base locale.
class LocalStore {
  LocalStore._(this._prefs);

  static const keyAccount = 'sokkar.compte';
  static const keyProfile = 'sokkar.profil';
  static const keyReadings = 'sokkar.glycemies';
  static const keyMeals = 'sokkar.repas';
  static const keyActivities = 'sokkar.activites';
  static const keyChat = 'sokkar.chat';
  static const keySettings = 'sokkar.reglages';

  static const _allKeys = <String>[
    keyAccount,
    keyProfile,
    keyReadings,
    keyMeals,
    keyActivities,
    keyChat,
    keySettings,
  ];

  final SharedPreferences _prefs;

  static Future<LocalStore> open() async =>
      LocalStore._(await SharedPreferences.getInstance());

  /// Lit un objet JSON. Renvoie `null` si la clé est absente ou illisible.
  Map<String, Object?>? readObject(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, Object?> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  /// Lit une liste d'objets JSON. Renvoie une liste vide en cas de problème :
  /// une donnée corrompue ne doit jamais empêcher l'application de démarrer.
  List<Map<String, Object?>> readList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return <Map<String, Object?>>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <Map<String, Object?>>[];
      }
      return decoded.whereType<Map<String, Object?>>().toList();
    } on FormatException {
      return <Map<String, Object?>>[];
    }
  }

  Future<void> write(String key, Object? value) async {
    if (value == null) {
      await _prefs.remove(key);
      return;
    }
    await _prefs.setString(key, jsonEncode(value));
  }

  Future<void> remove(String key) => _prefs.remove(key);

  /// Efface toutes les données de Sokkar, et seulement elles : les autres
  /// clés présentes sur l'appareil ne sont pas touchées.
  Future<void> clearAll() async {
    for (final key in _allKeys) {
      await _prefs.remove(key);
    }
  }
}
