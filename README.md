# Sokkar · Votre partenaire IA

Application mobile dont un agent IA guide les patients diabétiques (type 1 et
type 2) dans leurs repas, leur activité physique et leur suivi au quotidien.

Projet Mobile · Objectif 1 · INDP2A · 2026-2027.

Mohamed Yassine Kamoun · Chedi Ben Salem · Seifeddine Arfaoui ·
Rayhan Mokchaha · Ahmed Rayen Ben Hassine

## Contenu du dépôt

| Dossier | Contenu |
|---|---|
| `sokkar/` | L'application Flutter. Voir [son README](sokkar/README.md). |
| `Documents et Livrables/` | Cahier des charges, présentation, étude de marché. |
| `Pages/` | Maquettes des 16 écrans. |
| `Logos/` | Logos et icônes. |

## Technologies

Ce qui tourne aujourd'hui : Flutter (Dart) · SQLite via `drift` ·
Gemini appelé directement · Open Food Facts, base extraite et embarquée.

Ce que le cahier des charges prévoit en plus : Firebase (Authentication,
Firestore, Cloud Functions). **Rien n'en est encore branché.** L'application
est entièrement locale et ne dépend d'aucun serveur : elle fonctionne hors
connexion, ce qui est une qualité pour un patient qui consulte sa glycémie,
mais trois exigences restent ouvertes. Le détail et les raisons sont dans
[le README de l'application](sokkar/README.md).

Les règles d'alerte, elles, sont bien appliquées **avant** tout appel à l'IA
— simplement dans l'application plutôt que dans une Cloud Function.

## Installation de l'environnement

| | Étape | État |
|---|---|---|
| 1 | SDK Flutter depuis flutter.dev, ajouté au PATH | fait (3.47.9) |
| 2 | Android Studio (SDK Android et émulateur) | à faire |
| 3 | VS Code avec les extensions Flutter et Dart | à faire |
| 4 | `flutter doctor` | fait |
| 5 | Git et dépôt partagé | fait — [Sokkar---Projet-Mobile](https://github.com/MedYassineKamoun/Sokkar---Projet-Mobile) (privé) |
| 6 | Projet Firebase relié via FlutterFire CLI | à faire |

Tant que l'étape 2 n'est pas faite, l'application se lance sur Chrome avec
`flutter run -d chrome` ; l'émulateur Android demande le SDK Android.
Rien n'a encore été essayé sur un vrai appareil Android.

### Sur l'étape 6

Deux choses vérifiées sur la documentation officielle, qui changent l'ordre
de marche :

- **Les Cloud Functions ne sont pas disponibles sur le plan gratuit Spark**
  (toutes leurs lignes y sont marquées « Not applicable »). Il faut passer en
  Blaze, donc attacher un moyen de paiement.
- **Firebase AI Logic**, lui, fonctionne sur Spark avec l'API Gemini
  Developer, et permet d'appeler Gemini **sans clé dans l'application** :
  l'authentification passe par le projet Firebase et App Check.

Autrement dit, l'intention de la section 11 du cahier des charges — « la clé
API reste côté serveur, jamais dans l'application » — est atteignable sans
Cloud Function et sans frais. À noter : l'application d'App Check est
obligatoire depuis le 2 novembre 2026.

Authentication (50 000 utilisateurs actifs) et Firestore (1 Gio, 20 000
écritures et 50 000 lectures par jour) tiennent aussi dans le plan gratuit.

## Avertissement

Sokkar conseille, il ne remplace pas le médecin. Les seuils médicaux codés dans
l'application viennent des recommandations de l'ADA et doivent être relus par
un professionnel de santé avant tout usage réel.
