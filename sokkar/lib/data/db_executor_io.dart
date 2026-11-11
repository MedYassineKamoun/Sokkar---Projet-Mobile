import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

/// Ouverture de la base sur mobile et bureau.
///
/// Rien de particulier : `sqlite3_flutter_libs` embarque le moteur, et
/// drift pose le fichier dans le dossier de l'application.
QueryExecutor openSokkarDatabase() => driftDatabase(name: 'sokkar');
