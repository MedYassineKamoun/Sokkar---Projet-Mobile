import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import '../../widgets/sokkar_logo.dart';
import 'auth_widgets.dart';
import 'signin_screen.dart';

/// Écran 01 : inscription par e-mail et mot de passe (F1).
///
/// Le consentement au traitement des données de santé est obligatoire :
/// le bouton reste désactivé tant qu'il n'est pas coché.
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _consent = false;
  bool _obscure = true;

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || !_consent) {
      return;
    }
    // Compte local : le mot de passe n'est stocké que sous forme d'empreinte,
    // et la date du consentement est enregistrée avec lui (F1).
    //
    // C'est `_Root` qui décide de l'écran suivant, selon l'état — jamais
    // une navigation en dur, sinon une déconnexion ne ramènerait nulle
    // part. Mais cet écran-ci est empilé par-dessus la connexion : il faut
    // le refermer, sans quoi il resterait affiché devant le nouvel écran.
    final navigator = Navigator.of(context);
    await AppScope.of(context).signUp(
      email: _email.text,
      password: _password.text,
      firstName: _firstName.text,
      lastName: _lastName.text,
    );
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  title: 'Créer mon compte',
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: LabelledField(
                                label: 'Prénom',
                                child: TextFormField(
                                  controller: _firstName,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: const InputDecoration(
                                    hintText: 'Karim',
                                    prefixIcon: Icon(LucideIcons.user),
                                  ),
                                  validator: (v) =>
                                      (v != null && v.trim().isNotEmpty)
                                          ? null
                                          : 'Indiquez votre prénom.',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: LabelledField(
                                label: 'Nom',
                                child: TextFormField(
                                  controller: _lastName,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: const InputDecoration(
                                    hintText: 'Ben Salah',
                                  ),
                                  validator: (v) =>
                                      (v != null && v.trim().isNotEmpty)
                                          ? null
                                          : 'Indiquez votre nom.',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        LabelledField(
                          label: 'E-mail',
                          child: TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              hintText: 'prenom.nom@email.com',
                              prefixIcon: Icon(LucideIcons.mail),
                            ),
                            validator: (v) =>
                                (v != null && v.contains('@') && v.length > 4)
                                    ? null
                                    : 'Entrez un e-mail valide.',
                          ),
                        ),
                        const SizedBox(height: 16),
                        LabelledField(
                          label: 'Mot de passe',
                          child: TextFormField(
                            controller: _password,
                            obscureText: _obscure,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(LucideIcons.lock),
                              suffixIcon: ObscureToggle(
                                obscured: _obscure,
                                onToggle: () =>
                                    setState(() => _obscure = !_obscure),
                              ),
                            ),
                            validator: (v) => (v != null && v.length >= 8)
                                ? null
                                : '8 caractères au minimum.',
                          ),
                        ),
                        const SizedBox(height: 20),
                        _ConsentBox(
                          value: _consent,
                          onChanged: (v) => setState(() => _consent = v),
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.navy,
                          ),
                          onPressed: _consent ? _submit : null,
                          child: const Text('Créer mon compte'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // L'inscription s'ouvre maintenant par-dessus la connexion :
            // y « revenir » se fait en refermant, pas en empilant un
            // deuxième écran de connexion sur le premier.
            TextButton(
              onPressed: () {
                final navigator = Navigator.of(context);
                if (navigator.canPop()) {
                  navigator.pop();
                } else {
                  navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SigninScreen(),
                    ),
                  );
                }
              },
              child: RichText(
                text: const TextSpan(
                  style:
                      TextStyle(fontSize: 16, color: AppColors.textSecondary),
                  children: <InlineSpan>[
                    TextSpan(text: 'Déjà un compte ? '),
                    TextSpan(
                      text: 'Se connecter',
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
}

class _ConsentBox extends StatelessWidget {
  const _ConsentBox({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.greenLight,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: value ? AppColors.green : Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: value ? AppColors.green : AppColors.border,
                  width: 1.5,
                ),
              ),
              child: value
                  ? const Icon(LucideIcons.check, size: 18, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    AppStrings.consentLabel,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                      height: 1.3,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    AppStrings.consentDetail,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// En-tête bleu nuit commun à l'inscription et à la connexion.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 36,
        bottom: 76,
      ),
      child: const Column(
        children: <Widget>[
          SokkarLogoTile(),
          SizedBox(height: 20),
          Text(
            AppStrings.appName,
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 2),
          Text(
            AppStrings.tagline,
            style: TextStyle(fontSize: 16, color: AppColors.greenOnNavy),
          ),
        ],
      ),
    );
  }
}
