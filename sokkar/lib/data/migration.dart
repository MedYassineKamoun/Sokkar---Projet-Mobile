import '../models/account.dart';
import '../models/activity.dart';
import '../models/chat_message.dart';
import '../models/glucose_reading.dart';
import '../models/meal.dart';
import '../models/patient_profile.dart';
import 'local_store.dart';
import 'repository.dart';

/// Reprise des données écrites par la version précédente.
///
/// Jusqu'ici tout vivait dans `shared_preferences`, en sept blocs JSON. Un
/// patient qui met l'application à jour ne doit pas retrouver un journal
/// vide : on recopie une fois, puis on pose un drapeau.
///
/// Les anciennes clés ne sont pas effacées. Elles pèsent peu, et tant que
/// la reprise n'a pas fait ses preuves sur de vrais appareils, les jeter
/// serait un pari sans filet.
abstract final class LegacyMigration {
  /// Clé du drapeau. Sa présence signifie « déjà repris ».
  static const migratedKey = 'sokkar.repris';

  /// Recopie ce qui existe, et renvoie `true` si quelque chose a été repris.
  static Future<bool> run(LocalStore store, SokkarRepository repository) async {
    if (store.readObject(migratedKey) != null) {
      return false;
    }

    final accountJson = store.readObject(LocalStore.keyAccount);
    if (accountJson == null) {
      // Rien à reprendre : première installation. On pose quand même le
      // drapeau, pour ne pas relire ces clés à chaque démarrage.
      await store.write(migratedKey, <String, Object?>{'le': _now()});
      return false;
    }

    final accountId =
        await repository.saveAccount(Account.fromJson(accountJson));

    final profileJson = store.readObject(LocalStore.keyProfile);
    if (profileJson != null) {
      await repository.saveProfile(
        accountId,
        PatientProfile.fromJson(profileJson),
      );
    }

    for (final json in store.readList(LocalStore.keyReadings)) {
      await repository.addReading(accountId, GlucoseReading.fromJson(json));
    }
    for (final json in store.readList(LocalStore.keyMeals)) {
      await repository.addMeal(accountId, Meal.fromJson(json));
    }
    for (final json in store.readList(LocalStore.keyActivities)) {
      await repository.addActivity(accountId, Activity.fromJson(json));
    }

    // L'ancien chat était une liste plate, sans notion de conversation.
    // Tout part donc dans une seule conversation, nommée d'après la
    // première question du patient.
    final messages =
        store.readList(LocalStore.keyChat).map(ChatMessage.fromJson).toList();
    if (messages.isNotEmpty) {
      final conversationId = await repository.createConversation(
        accountId,
        title: titleFrom(messages),
      );
      for (final message in messages) {
        await repository.addMessage(conversationId, message);
      }
    }

    await store.write(migratedKey, <String, Object?>{'le': _now()});
    return true;
  }

  /// Le titre de la conversation reprise : la première question du patient,
  /// raccourcie. À défaut, une date.
  static String titleFrom(List<ChatMessage> messages) {
    final premiere = messages
        .where((m) => m.role == ChatRole.patient && m.text.trim().isNotEmpty)
        .firstOrNull;
    if (premiere == null) {
      return 'Conversation reprise';
    }
    return shortTitle(premiere.text);
  }

  /// Coupe un titre à 48 caractères, sur un espace quand c'est possible :
  /// couper au milieu d'un mot se voit tout de suite dans une liste.
  static String shortTitle(String texte) {
    final propre = texte.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (propre.length <= 48) {
      return propre;
    }
    final coupe = propre.substring(0, 48);
    final espace = coupe.lastIndexOf(' ');
    return '${espace > 24 ? coupe.substring(0, espace) : coupe}…';
  }

  static String _now() => DateTime.now().toIso8601String();
}
