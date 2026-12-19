import 'package:flutter/material.dart';

import 'core/constants/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'data/app_state.dart';
import 'features/auth/signin_screen.dart';
import 'features/onboarding/profile_wizard_screen.dart';
import 'widgets/main_shell.dart';

class SokkarApp extends StatelessWidget {
  const SokkarApp({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        // L'application est en français uniquement dans le MVP (section 4).
        home: const _Root(),
      ),
    );
  }
}

/// Décide de l'écran de départ selon ce qui est déjà enregistré localement.
class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    // La connexion est la porte d'entrée, toujours : c'est l'écran qu'on
    // attend en ouvrant une application. L'inscription s'ouvre par-dessus,
    // depuis le lien qu'il porte. Quand l'appareil n'a aucun compte — après
    // un effacement — l'écran de connexion le dit et renvoie au même
    // endroit, plutôt que de court-circuiter la navigation.
    if (!state.isSignedIn) {
      return const SigninScreen();
    }
    if (!state.hasProfile) {
      return const ProfileWizardScreen();
    }
    return const MainShell();
  }
}
