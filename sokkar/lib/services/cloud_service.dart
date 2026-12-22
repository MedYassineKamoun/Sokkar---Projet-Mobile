import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Miroir Firebase du compte local.
///
/// Le compte local reste la référence : toute erreur est rattrapée ici, pour
/// que l'application fonctionne hors connexion et dans les tests. Rien n'est
/// attendu par l'appelant — sans réseau, Firestore met les écritures en file
/// et un `await` gèlerait l'écran.
class CloudService {
  /// Connecte le compte à Firebase, ou le crée s'il n'y existe pas encore.
  ///
  /// Renvoie `true` si la session Firebase est ouverte. Le résultat n'est pas
  /// attendu par l'application, mais il rend la fonction testable et il est
  /// tracé : sans lui, un miroir qui ne marche plus ne se voit nulle part.
  static Future<bool> connecte(String email, String password) async {
    try {
      await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email, password: password);
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code != 'user-not-found' && e.code != 'invalid-credential') {
        debugPrint('Sokkar : connexion Firebase refusée — ${e.code}');
        return false;
      }
      return _cree(email, password);
    } catch (e) {
      debugPrint('Sokkar : Firebase indisponible — $e');
      return false;
    }
  }

  /// Le compte n'existe pas encore chez Firebase : on le crée.
  ///
  /// `email-already-in-use` signifie que l'adresse est prise avec un autre
  /// mot de passe — le cas d'un compte effacé puis recréé localement. Le
  /// miroir est alors impossible, et c'est dit plutôt qu'avalé.
  static Future<bool> _cree(String email, String password) async {
    try {
      await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: password);
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        debugPrint(
          'Sokkar : cette adresse existe déjà chez Firebase avec un autre '
          'mot de passe. Le miroir restera inactif pour ce compte.',
        );
      } else {
        debugPrint('Sokkar : création du compte Firebase refusée — ${e.code}');
      }
      return false;
    } catch (e) {
      debugPrint('Sokkar : Firebase indisponible — $e');
      return false;
    }
  }

  static Future<void> saveProfile(Map<String, Object?> profil) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        <String, Object?>{
          'profile': profil,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('Sokkar : profil non synchronisé — $e');
    }
  }

  static Future<void> signOut() async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (e) {
      debugPrint('Sokkar : déconnexion Firebase impossible — $e');
    }
  }

  /// Efface le profil dans le cloud, puis supprime le compte Firebase.
  ///
  /// Supprimer le compte est nécessaire, pas un zèle : sans cela, l'adresse
  /// reste prise chez Firebase. Une réinscription locale avec un autre mot
  /// de passe ne pourrait plus jamais s'y rattacher, et le patient n'en
  /// verrait rien. Si Firebase refuse (session trop ancienne), on ferme au
  /// moins la session.
  static Future<void> erase() async {
    // `FirebaseAuth.instance` lève si Firebase n'est pas initialisé : la
    // lecture est donc dans le `try`, sinon « Effacer mes données » plante
    // pour tout patient hors Firebase. Un test couvre ce cas.
    final User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (e) {
      debugPrint('Sokkar : Firebase indisponible — $e');
      return;
    }
    if (user == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .delete();
    } catch (e) {
      debugPrint('Sokkar : profil non effacé dans le cloud — $e');
    }
    try {
      await user.delete();
      return;
    } on FirebaseAuthException catch (e) {
      debugPrint('Sokkar : compte Firebase non supprimé — ${e.code}');
    } catch (e) {
      debugPrint('Sokkar : compte Firebase non supprimé — $e');
    }
    await signOut();
  }
}
