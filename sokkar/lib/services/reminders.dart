import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Les rappels quotidiens (F10).
///
/// Trois notifications par jour, à heures fixes, qui invitent à noter —
/// jamais à agir. Un rappel ne donne aucun conseil : les règles de sécurité
/// sont évaluées par du code au moment de la saisie, pas par une
/// notification envoyée à l'aveugle des heures plus tôt.
///
/// **Le navigateur ne sait pas programmer une notification.**
/// `zonedSchedule` y lève `UnsupportedError`. L'écran de profil le dit au
/// patient plutôt que d'afficher un interrupteur qui ne ferait rien.
class Reminders {
  Reminders({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _pret = false;

  /// Un rappel programmé est-il possible sur cette plateforme ?
  ///
  /// Sur le web, non : voir le commentaire de classe. Ailleurs, oui.
  static bool get supportes => !kIsWeb;

  /// Les trois moments de la journée.
  ///
  /// Choisis pour suivre une journée ordinaire — à jeun au réveil, après le
  /// déjeuner, en fin d'après-midi pour bouger. Les identifiants sont fixes
  /// pour qu'une reprogrammation remplace l'ancienne au lieu de s'empiler.
  @visibleForTesting
  static const rappels = <({int id, int heure, int minute, String titre,
      String texte})>[
    (
      id: 1,
      heure: 8,
      minute: 0,
      titre: 'Votre glycémie du matin',
      texte: 'Pensez à noter votre mesure à jeun dans Sokkar.',
    ),
    (
      id: 2,
      heure: 13,
      minute: 30,
      titre: 'Votre repas',
      texte: 'Décrivez votre déjeuner : Sokkar estimera les glucides.',
    ),
    (
      id: 3,
      heure: 18,
      minute: 30,
      titre: 'Votre activité',
      texte: 'Une marche, du ménage, du sport ? Notez-le dans le journal.',
    ),
  ];

  /// Prépare le greffon et le fuseau de l'appareil.
  ///
  /// Sans le fuseau, `timezone` retombe sur UTC et un rappel de 8 h partirait
  /// à 9 h en Tunisie. Appelé une seule fois, à la demande : rien n'est
  /// initialisé tant que le patient n'active pas les rappels.
  Future<void> _preparer() async {
    if (_pret) {
      return;
    }
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation(await FlutterTimezone.getLocalTimezone()));
    } on Exception {
      // Fuseau inconnu : on reste sur UTC plutôt que d'échouer. Les rappels
      // seront décalés, ce qui vaut mieux que pas de rappel du tout.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          // L'autorisation est demandée au moment de l'activation, pas au
          // premier lancement : le patient comprend alors pourquoi.
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _pret = true;
  }

  /// Demande l'autorisation, puis programme les trois rappels.
  ///
  /// Rend `false` si la plateforme ne sait pas programmer, ou si le patient
  /// refuse l'autorisation — l'interrupteur doit alors revenir en arrière
  /// au lieu de rester allumé sur une promesse vide.
  Future<bool> activer() async {
    if (!supportes) {
      return false;
    }
    await _preparer();

    if (!await _autoriser()) {
      return false;
    }

    for (final r in rappels) {
      await _plugin.zonedSchedule(
        id: r.id,
        title: r.titre,
        body: r.texte,
        scheduledDate: _prochaine(r.heure, r.minute),
        notificationDetails: _details,
        // Inexact à dessein : le mode exact demande une autorisation
        // supplémentaire depuis Android 12, et un rappel qui arrive à
        // 8 h 05 au lieu de 8 h 00 remplit exactement le même rôle.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        // Répète chaque jour à la même heure.
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
    return true;
  }

  /// Annule tous les rappels.
  Future<void> desactiver() async {
    if (!supportes) {
      return;
    }
    await _preparer();
    for (final r in rappels) {
      await _plugin.cancel(id: r.id);
    }
  }

  Future<bool> _autoriser() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
    }
    return true;
  }

  /// La prochaine occurrence de cette heure : aujourd'hui si elle est encore
  /// devant nous, demain sinon.
  static tz.TZDateTime _prochaine(int heure, int minute) {
    final maintenant = tz.TZDateTime.now(tz.local);
    var quand = tz.TZDateTime(
      tz.local,
      maintenant.year,
      maintenant.month,
      maintenant.day,
      heure,
      minute,
    );
    if (!quand.isAfter(maintenant)) {
      quand = quand.add(const Duration(days: 1));
    }
    return quand;
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'sokkar_rappels',
      'Rappels de suivi',
      channelDescription:
          'Invitations à noter la glycémie, les repas et l’activité.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(),
  );
}
