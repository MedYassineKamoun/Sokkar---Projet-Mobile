import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Miroir Firebase du compte local.
///
/// Le compte local reste la référence : toute erreur est avalée ici, pour
/// que l'application fonctionne hors connexion et dans les tests.
class CloudService {
  /// Connecte le compte à Firebase, ou le crée s'il n'y existe pas encore.
  static Future<void> connecte(String email, String password) async {
    try {
      await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException {
      try {
        await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);
      } catch (e) {
        debugPrint('Sokkar : Firebase indisponible — $e');
      }
    } catch (e) {
      debugPrint('Sokkar : Firebase indisponible — $e');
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
    } catch (_) {}
  }

  /// Efface le profil dans le cloud, puis ferme la session Firebase.
  static Future<void> erase() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).delete();
      }
    } catch (_) {}
    await signOut();
  }
}