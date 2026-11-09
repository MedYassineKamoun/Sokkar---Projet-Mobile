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

Flutter (Dart) · Firebase (Authentication, Firestore, Cloud Functions) ·
Gemini via API · Open Food Facts.

L'application ne parle jamais directement à Gemini : elle passe par une Cloud
Function, qui applique d'abord les règles d'alerte puis appelle l'IA. La clé
API reste côté serveur.

## Installation de l'environnement

| | Étape | État |
|---|---|---|
| 1 | SDK Flutter depuis flutter.dev, ajouté au PATH | fait (3.47.9) |
| 2 | Android Studio (SDK Android et émulateur) | à faire |
| 3 | VS Code avec les extensions Flutter et Dart | à faire |
| 4 | `flutter doctor` | fait |
| 5 | Git et dépôt partagé | dépôt local créé, pas encore de remote |
| 6 | Projet Firebase relié via FlutterFire CLI | à faire |

Tant que l'étape 2 n'est pas faite, l'application se lance sur Chrome avec
`flutter run -d chrome` ; l'émulateur Android demande le SDK Android.

## Avertissement

Sokkar conseille, il ne remplace pas le médecin. Les seuils médicaux codés dans
l'application viennent des recommandations de l'ADA et doivent être relus par
un professionnel de santé avant tout usage réel.
