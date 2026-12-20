import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import 'auth_widgets.dart';
import 'signup_screen.dart';

/// Connexion au compte local (F1).
///
/// La vérification se fait sur l'appareil, contre l'empreinte enregistrée à
/// l'inscription. Il n'y a pas de récupération de mot de passe : seul
/// l'effacement des données permet de repartir de zéro.
class SigninScreen extends StatefulWidget {
  const SigninScreen({super.key});

  @override
  State<SigninScreen> createState() => _SigninScreenState();
}

class _SigninScreenState extends State<SigninScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _prefilled = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // L'e-mail du compte est déjà connu : on le pré-remplit.
    if (!_prefilled) {
      _prefilled = true;
      final account = AppScope.of(context).account;
      if (account != null) {
        _email.text = account.email;
      }
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ok = await AppScope.of(context).signIn(
      email: _email.text,
      password: _password.text,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _error = ok ? null : 'E-mail ou mot de passe incorrect.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasAccount = AppScope.of(context).hasAccount;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: <Widget>[
            const AuthHeader(),
            Transform.translate(
              offset: const Offset(0, -40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AuthCard(
                  title: 'Me connecter',
                  child: hasAccount
                      ? _buildForm()
                      : const _NoAccount(),
                ),
              ),
            ),
            // Le pendant du lien « Déjà un compte ? » de l'inscription.
            // Inutile quand il n'y a aucun compte : la carte affiche alors
            // déjà son propre bouton de création.
            if (hasAccount)
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const SignupScreen()),
                ),
                child: RichText(
                  text: const TextSpan(
                    style: TextStyle(
                      fontSize: 16,
                      color: AppColors.textSecondary,
                    ),
                    children: <InlineSpan>[
                      TextSpan(text: 'Pas encore de compte ? '),
                      TextSpan(
                        text: 'Créer un compte',
                        style: TextStyle(
                          color: AppColors.green,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 40),
            const DisclaimerFooter(),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LabelledField(
          label: 'E-mail',
          child: TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              prefixIcon: Icon(LucideIcons.mail),
            ),
          ),
        ),
        const SizedBox(height: 16),
        LabelledField(
          label: 'Mot de passe',
          child: TextField(
            controller: _password,
            obscureText: _obscure,
            autofocus: true,
            decoration: InputDecoration(
              prefixIcon: const Icon(LucideIcons.lock),
              errorText: _error,
            suffixIcon: IconButton(
              icon: Icon(
                _obscure ? Icons.visibility : Icons.visibility_off,
              ),
              onPressed: () {
                setState(() {
                  _obscure = !_obscure;
                });
              },
              ),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.navy),
          onPressed: _submit,
          child: const Text('Me connecter'),
        ),
      ],
    );
  }
}

/// Cas où quelqu'un ouvre la connexion alors qu'aucun compte n'existe sur
/// l'appareil : il n'y a rien à quoi se connecter.
class _NoAccount extends StatelessWidget {
  const _NoAccount();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Aucun compte n’existe sur cet appareil. Les données de Sokkar '
          'restent en local : il faut donc créer un compte ici.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 18),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.navy),
          // `push` et non `pushReplacement` : la connexion est la racine
          // depuis laquelle on part, il faut pouvoir y revenir.
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SignupScreen()),
          ),
          child: const Text('Créer mon compte'),
        ),
      ],
    );
  }
}
