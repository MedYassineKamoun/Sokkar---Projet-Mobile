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
    required this.passwordHash,
    required this.salt,
    required this.consentGivenAt,
  });

  factory Account.create({
    required String email,
    required String password,
    required DateTime consentGivenAt,
  }) {
    final salt = _newSalt();
    return Account(
      email: email.trim().toLowerCase(),
      passwordHash: hashPassword(password, salt),
      salt: salt,
      consentGivenAt: consentGivenAt,
    );
  }

  factory Account.fromJson(Map<String, Object?> json) => Account(
        email: json['email'] as String? ?? '',
        passwordHash: json['passwordHash'] as String? ?? '',
        salt: json['salt'] as String? ?? '',
        consentGivenAt: DateTime.parse(json['consentGivenAt'] as String),
      );

  final String email;
  final String passwordHash;
  final String salt;

  /// Date du consentement explicite au traitement des données de santé (F1).
  final DateTime consentGivenAt;

  bool matches(String password) => hashPassword(password, salt) == passwordHash;

  Map<String, Object?> toJson() => <String, Object?>{
        'email': email,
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
