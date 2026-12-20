import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Compte local du patient (F1).
///
/// Il n'y a pas de serveur : le mot de passe n'est jamais stocké en clair,
/// mais une empreinte locale ne protège pas grand-chose face à quelqu'un qui
/// a accès au téléphone. C'est un écart assumé par rapport au cahier des
/// charges, qui prévoyait Firebase Authentication. Voir le README.
class Account {
  const Account({
    required this.email,
    this.firstName = '',
    this.lastName = '',
    required this.passwordHash,
    required this.salt,
    required this.consentGivenAt,
  });

  factory Account.create({
    required String email,
    required String password,
    required DateTime consentGivenAt,
    String firstName = '',
    String lastName = '',
  }) {
    final salt = _newSalt();
    return Account(
      email: email.trim().toLowerCase(),
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      passwordHash: hashPassword(password, salt),
      salt: salt,
      consentGivenAt: consentGivenAt,
    );
  }

  factory Account.fromJson(Map<String, Object?> json) => Account(
        email: json['email'] as String? ?? '',
        firstName: json['firstName'] as String? ?? '',
        lastName: json['lastName'] as String? ?? '',
        passwordHash: json['passwordHash'] as String? ?? '',
        salt: json['salt'] as String? ?? '',
        consentGivenAt: DateTime.parse(json['consentGivenAt'] as String),
      );

  final String email;

  /// Identité du patient, demandée à l'inscription (section 7 du cahier
  /// des charges). Elle ne sert qu'à l'affichage : `toAiContext` ne la
  /// contient pas, et un test échoue si elle s'y glisse.
  ///
  /// Vide sur les comptes créés avant que ces champs existent.
  final String firstName;
  final String lastName;

  final String passwordHash;
  final String salt;

  /// Date du consentement explicite au traitement des données de santé (F1).
  final DateTime consentGivenAt;

  bool matches(String password) => hashPassword(password, salt) == passwordHash;

  /// « Prénom Nom », ou l'un des deux, ou la partie gauche de l'e-mail
  /// quand le compte est antérieur à ces champs.
  String get displayName {
    final complet = <String>[firstName, lastName]
        .where((part) => part.isNotEmpty)
        .join(' ');
    if (complet.isNotEmpty) {
      return complet;
    }
    final avantArobase = email.split('@').first;
    return avantArobase.isEmpty ? 'Patient' : avantArobase;
  }

  /// Ce qu'on affiche pour saluer : le prénom seul si on l'a.
  String get greetingName => firstName.isNotEmpty ? firstName : displayName;

  Map<String, Object?> toJson() => <String, Object?>{
        'email': email,
        'firstName': firstName,
        'lastName': lastName,
        'passwordHash': passwordHash,
        'salt': salt,
        'consentGivenAt': consentGivenAt.toIso8601String(),
      };

  static String hashPassword(String password, String salt) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  static String _newSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64Url.encode(bytes);
  }
}
