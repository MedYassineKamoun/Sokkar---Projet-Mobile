/// Ouvre la base selon la plateforme.
///
/// L'import conditionnel évite de faire entrer le code web dans la version
/// mobile, et inversement : les deux dépendent de bibliothèques que l'autre
/// plateforme ne sait pas compiler.
library;

export 'db_executor_io.dart'
    if (dart.library.js_interop) 'db_executor_web.dart';
