import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:sqlite3/wasm.dart';

/// Ouverture de la base dans un navigateur.
///
/// Le chemin recommandé par drift fait tourner SQLite dans un *shared
/// worker*, pour ne pas bloquer l'interface. Il demande deux choses que
/// tous les navigateurs n'accordent pas : la création d'un worker dédié
/// depuis un worker partagé, et `SharedArrayBuffer`, lequel n'est exposé
/// qu'aux pages servies avec les en-têtes d'isolation d'origine
/// (`Cross-Origin-Opener-Policy` et `Cross-Origin-Embedder-Policy`).
///
/// On charge donc le moteur dans le fil principal, avec IndexedDB comme
/// système de fichiers. C'est plus lent sur de gros volumes — ici, quelques
/// milliers de lignes — mais cela fonctionne partout, sans en-tête
/// particulier à configurer sur le serveur.
///
/// Le web n'est de toute façon que le banc d'essai : l'application est
/// livrée sur Android, où SQLite tourne en natif.
QueryExecutor openSokkarDatabase() => LazyDatabase(() async {
      final sqlite3 = await WasmSqlite3.loadFromUrl(
        Uri.parse('sqlite3.wasm'),
      );
      sqlite3.registerVirtualFileSystem(
        await IndexedDbFileSystem.open(dbName: 'sokkar'),
        makeDefault: true,
      );
      return WasmDatabase(sqlite3: sqlite3, path: '/sokkar.db');
    });
