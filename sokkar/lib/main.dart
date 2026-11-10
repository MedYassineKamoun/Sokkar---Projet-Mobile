import 'package:flutter/material.dart';

import 'app.dart';
import 'data/app_state.dart';

Future<void> main() async {
  // Nécessaire avant de lire le stockage local et les assets.
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();
  runApp(SokkarApp(state: state));
}
