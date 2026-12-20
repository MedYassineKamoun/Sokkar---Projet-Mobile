import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../data/food_repository.dart';
import '../../models/food_product.dart';
import '../../models/meal.dart';
import '../../models/patient_profile.dart';
import '../../widgets/sokkar_logo.dart';
import 'barcode_camera.dart';

/// Écran 05 : scan d'un produit (F5).
///
/// Le code-barres se lit à la caméra, se tape à la main, ou le produit se
/// cherche par son nom. La recherche tape dans la base embarquée, donc
/// sans connexion.
///
/// Open Food Facts ne fournit pas d'index glycémique : l'avis s'appuie sur
/// les glucides, les sucres, les fibres et le Nutri-Score (point à corriger
/// dans la présentation, section 13 du cahier des charges).
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _query = TextEditingController();
  List<FoodProduct> _results = const <FoodProduct>[];
  FoodProduct? _selected;
  bool _searched = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search(String raw) {
    final foods = AppScope.of(context).foods;
    final query = raw.trim();
    setState(() {
      _searched = query.isNotEmpty;
      _selected = null;
      if (query.isEmpty) {
        _results = const <FoodProduct>[];
        return;
      }
      // Une suite de chiffres, c'est un code-barres.
      if (RegExp(r'^\d{6,}$').hasMatch(query)) {
        final found = foods.byBarcode(query);
        _results = found == null ? const <FoodProduct>[] : <FoodProduct>[found];
        _selected = found;
        return;
      }
      _results = foods.search(query);
    });
  }

  /// Ouvre la caméra, puis cherche le code lu dans la base embarquée.
  Future<void> _scanParCamera() async {
    final code = await BarcodeCameraPage.ouvrir(context);
    if (code == null || !mounted) {
      return;
    }
    // On remplit le champ : le patient voit ce qui a été lu, et peut le
    // corriger si l'étiquette était abîmée.
    _query.text = code;
    _search(code);
  }

  void _rescan() {
    setState(() {
      _selected = null;
      _searched = false;
      _results = const <FoodProduct>[];
      _query.clear();
    });
  }

  /// Enregistre le produit pour la quantité choisie.
  ///
  /// Les valeurs d'Open Food Facts sont données pour 100 g : la règle de
  /// trois est la même que dans la feuille de saisie d'un repas, pour que
  /// deux chemins différents n'aboutissent pas à deux chiffres différents.
  Future<void> _addToJournal(FoodProduct product, int grammes) async {
    final state = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final now = DateTime.now();
    final glucides = product.carbsFor(grammes);

    await state.addMeal(
      Meal(
        // La quantité fait partie de la description : relu trois semaines
        // plus tard, « Yaourt nature (125 g) » se comprend, « Yaourt
        // nature » ne dit plus rien.
        description: '${product.displayName} ($grammes g)',
        eatenAt: now,
        label: Meal.labelFromHour(now),
        estimatedCarbsG: glucides,
      ),
    );
    if (!mounted) {
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${product.name} ajouté au journal pour $grammes g '
          '(≈ ${glucides.round()} g de glucides).',
        ),
      ),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final selected = _selected;

    return Scaffold(
      backgroundColor: AppColors.navy,
      body: Column(
        children: <Widget>[
          _ScanHeader(
            controller: _query,
            onSearch: _search,
            onCamera: _scanParCamera,
            // Une fois la fiche ouverte, le cadre se réduit pour lui
            // laisser la place.
            compact: selected != null,
          ),
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 5,
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Expanded(
                    child: selected != null
                        ? _ProductSheet(
                            product: selected,
                            profile: state.profile,
                            onRescan: _rescan,
                            onAdd: (grammes) =>
                                _addToJournal(selected, grammes),
                          )
                        : _ResultsList(
                            results: _results,
                            searched: _searched,
                            count: state.foods.count,
                            source: state.foods.source,
                            onPick: (p) => setState(() => _selected = p),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanHeader extends StatelessWidget {
  const _ScanHeader({
    required this.controller,
    required this.onSearch,
    required this.onCamera,
    required this.compact,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSearch;
  final VoidCallback onCamera;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        left: 20,
        right: 20,
        bottom: 16,
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              InkWell(
                onTap: () => Navigator.of(context).maybePop(),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child:
                      const Icon(LucideIcons.chevronLeft, color: Colors.white),
                ),
              ),
              const Expanded(
                child: Text(
                  'Scanner un produit',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 44),
            ],
          ),
          SizedBox(height: compact ? 10 : 16),
          // Le cadre de visée de la maquette ouvre la caméra. Elle ne
          // tourne que le temps du scan : un aperçu permanent derrière
          // l'écran de recherche viderait la batterie pour rien.
          Semantics(
            button: true,
            label: 'Scanner un code-barres avec la caméra',
            child: InkWell(
              onTap: onCamera,
              borderRadius: BorderRadius.circular(18),
              child: _ScanFrame(height: compact ? 72 : 118),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(color: AppColors.navy),
            decoration: InputDecoration(
              hintText: 'Nom du produit ou code-barres',
              prefixIcon: const Icon(LucideIcons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: onSearch,
          ),
          if (!compact) ...<Widget>[
            const SizedBox(height: 10),
            const Text(
              'Touchez le cadre pour scanner, ou tapez le code-barres '
              'ou le nom',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ],
        ],
      ),
    );
  }
}

/// Le cadre de visée de la maquette, dessiné plutôt qu'importé.
class _ScanFrame extends StatelessWidget {
  const _ScanFrame({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _FramePainter()),
    );
  }
}

class _FramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const inset = 36.0;
    const corner = 34.0;
    final rect = Rect.fromLTWH(
      inset,
      0,
      size.width - inset * 2,
      size.height,
    );

    final brackets = Paint()
      ..color = AppColors.greenOnNavy
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const r = 18.0;
    final path = Path()
      // Coin haut gauche
      ..moveTo(rect.left, rect.top + corner)
      ..lineTo(rect.left, rect.top + r)
      ..arcToPoint(Offset(rect.left + r, rect.top),
          radius: const Radius.circular(r))
      ..lineTo(rect.left + corner, rect.top)
      // Coin haut droit
      ..moveTo(rect.right - corner, rect.top)
      ..lineTo(rect.right - r, rect.top)
      ..arcToPoint(Offset(rect.right, rect.top + r),
          radius: const Radius.circular(r))
      ..lineTo(rect.right, rect.top + corner)
      // Coin bas droit
      ..moveTo(rect.right, rect.bottom - corner)
      ..lineTo(rect.right, rect.bottom - r)
      ..arcToPoint(Offset(rect.right - r, rect.bottom),
          radius: const Radius.circular(r))
      ..lineTo(rect.right - corner, rect.bottom)
      // Coin bas gauche
      ..moveTo(rect.left + corner, rect.bottom)
      ..lineTo(rect.left + r, rect.bottom)
      ..arcToPoint(Offset(rect.left, rect.bottom - r),
          radius: const Radius.circular(r))
      ..lineTo(rect.left, rect.bottom - corner);
    canvas.drawPath(path, brackets);

    // Un code-barres figuré, comme dans la maquette.
    final bars = Paint()..color = Colors.white.withValues(alpha: 0.55);
    const widths = <double>[3, 6, 2, 4, 3, 7, 2, 3, 5, 2, 6, 3, 4, 2, 5, 3];
    final barsWidth = widths.fold<double>(0, (sum, w) => sum + w + 3) - 3;
    var x = rect.center.dx - barsWidth / 2;
    final top = rect.center.dy - rect.height * 0.3;
    final bottom = rect.center.dy + rect.height * 0.3;
    for (final w in widths) {
      canvas.drawRect(Rect.fromLTRB(x, top, x + w, bottom), bars);
      x += w + 3;
    }

    // Le trait de lecture.
    final line = Paint()
      ..shader = const LinearGradient(
        colors: <Color>[
          Color(0x00FF7A5C),
          Color(0xFFFF7A5C),
          Color(0x00FF7A5C),
        ],
      ).createShader(rect)
      ..strokeWidth = 2.5;
    canvas.drawLine(
      Offset(rect.left - 10, rect.center.dy),
      Offset(rect.right + 10, rect.center.dy),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ResultsList extends StatelessWidget {
  const _ResultsList({
    required this.results,
    required this.searched,
    required this.count,
    required this.source,
    required this.onPick,
  });

  final List<FoodProduct> results;
  final bool searched;
  final int count;
  final String source;
  final ValueChanged<FoodProduct> onPick;

  @override
  Widget build(BuildContext context) {
    if (searched && results.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: _NotFound(),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: <Widget>[
        Text(
          '$count produits dans la base · source $source',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        for (final product in results)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                product.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${product.brand ?? 'sans marque'} · '
                '${product.carbs100g.toStringAsFixed(1)} g de glucides '
                'pour 100 g',
              ),
              trailing: NutriScoreBadge(grade: product.nutriscore),
              onTap: () => onPick(product),
            ),
          ),
      ],
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.alertSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Produit absent de la base',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            'La base est figée dans l’application : elle ne contient pas '
            'tous les produits. Vous pouvez décrire ce que vous mangez dans '
            'le chat, Sokkar l’estimera.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Fiche nutritionnelle et avis de Sokkar.
class _ProductSheet extends StatefulWidget {
  const _ProductSheet({
    required this.product,
    required this.profile,
    required this.onRescan,
    required this.onAdd,
  });

  final FoodProduct product;
  final PatientProfile? profile;
  final VoidCallback onRescan;

  /// Reçoit la quantité consommée, en grammes.
  final ValueChanged<int> onAdd;

  @override
  State<_ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends State<_ProductSheet> {
  /// Bornes du curseur : en dessous de 10 g l'estimation ne veut plus rien
  /// dire, au-dessus de 1 kg on n'est plus devant une portion.
  static const _min = 10;
  static const _max = 1000;
  static const _pas = 10;

  /// Le paquet quand on le connaît, 100 g sinon — et toujours dans les
  /// bornes du curseur, sinon il n'afficherait pas la valeur de départ.
  late int _grammes = _dansLesBornes(widget.product.packGrams ?? 100);

  static int _dansLesBornes(int grammes) {
    final arrondi = (grammes / _pas).round() * _pas;
    return arrondi.clamp(_min, _max);
  }

  double get _glucides => widget.product.carbsFor(_grammes);

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final profile = widget.profile;
    final onRescan = widget.onRescan;
    return Column(
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          product.name,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pour 100 g · source Open Food Facts',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  NutriScoreScale(grade: product.nutriscore),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: <Widget>[
                  _Nutrient(
                    value: product.carbs100g,
                    label: 'Glucides',
                    color: AppColors.navy,
                  ),
                  _Nutrient(
                    value: product.sugars100g,
                    label: 'dont sucres',
                    color: AppColors.alert,
                  ),
                  _Nutrient(
                    value: product.fiber100g,
                    label: 'Fibres',
                    color: AppColors.green,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _QuantiteCard(
                grammes: _grammes,
                glucides: _glucides,
                paquet: product.quantity,
                min: _min,
                max: _max,
                pas: _pas,
                onChanged: (g) => setState(() => _grammes = g),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SokkarLogoAvatar(radius: 20),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Avis de Sokkar',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text.rich(
                            TextSpan(
                              style: const TextStyle(
                                fontSize: 16,
                                height: 1.35,
                                color: AppColors.navy,
                              ),
                              children: <InlineSpan>[
                                TextSpan(text: advice(product, profile)),
                                const TextSpan(
                                  text: ' Selon votre profil.',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: onRescan,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    textStyle: AppTheme.buttonLabel(fontSize: 15),
                  ),
                  child: const Text('Rescanner'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => widget.onAdd(_grammes),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    textStyle: AppTheme.buttonLabel(fontSize: 15),
                  ),
                  child: const Text('Ajouter au journal'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Avis construit à partir des règles, sans appel au modèle : il doit être
  /// le même hors ligne et toujours cohérent avec le profil.
  static String advice(FoodProduct product, PatientProfile? profile) {
    final exclu = profile?.excludedFoods.firstWhere(
      (x) => FoodRepository.normalize(product.name)
          .contains(FoodRepository.normalize(x)),
      orElse: () => '',
    );
    if (exclu != null && exclu.isNotEmpty) {
      return 'Vous avez exclu « $exclu » de votre alimentation : ce produit '
          'ne vous convient pas.';
    }

    final phrases = <String>[];
    if (product.carbs100g >= 50) {
      phrases.add('Très riche en glucides');
    } else if (product.carbs100g >= 20) {
      phrases.add('Riche en glucides');
    } else if (product.carbs100g <= 5) {
      phrases.add('Pauvre en glucides');
    } else {
      phrases.add('Teneur modérée en glucides');
    }

    if (product.isSugarHeavy) {
      phrases.add('beaucoup de sucres');
    }
    if (product.isFiberRich) {
      phrases.add('bonne teneur en fibres, ce qui ralentit la montée de '
          'la glycémie');
    } else if (product.fiber100g != null) {
      phrases.add('peu de fibres');
    }

    final conseil = product.carbs100g >= 20 || product.isSugarHeavy
        ? ' À garder pour une petite portion, plutôt après un repas.'
        : ' Il s’intègre facilement à un repas.';

    final prudence = (profile?.isOnInsulin ?? false)
        ? ' Sous insuline, tenez-en compte dans votre suivi.'
        : '';

    return '${phrases.join(', ')}.$conseil$prudence';
  }
}

/// Le choix de la quantité consommée, sur la fiche d'un produit scanné.
///
/// Les valeurs d'Open Food Facts sont données pour 100 g, et c'est ce que
/// le journal enregistrait jusqu'ici, quel que soit ce qui avait été mangé.
/// Personne ne mange 100 g de tout : sans cette carte, l'estimation des
/// glucides était fausse dès que la portion ne faisait pas exactement un
/// demi-paquet.
class _QuantiteCard extends StatelessWidget {
  const _QuantiteCard({
    required this.grammes,
    required this.glucides,
    required this.paquet,
    required this.min,
    required this.max,
    required this.pas,
    required this.onChanged,
  });

  final int grammes;
  final double glucides;
  final String? paquet;
  final int min;
  final int max;
  final int pas;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final paquetConnu = paquet?.trim();

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Quantité consommée',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
              ),
              Text(
                '$grammes g',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.green,
                ),
              ),
            ],
          ),
          Text(
            paquetConnu == null || paquetConnu.isEmpty
                ? '≈ ${glucides.round()} g de glucides'
                : '≈ ${glucides.round()} g de glucides · paquet de '
                    '$paquetConnu',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Row(
            children: <Widget>[
              IconButton(
                icon: const Icon(LucideIcons.minus),
                tooltip: 'Moins $pas g',
                onPressed:
                    grammes <= min ? null : () => onChanged(grammes - pas),
              ),
              Expanded(
                child: Slider(
                  value: grammes.toDouble(),
                  min: min.toDouble(),
                  max: max.toDouble(),
                  divisions: (max - min) ~/ pas,
                  activeColor: AppColors.green,
                  label: '$grammes g',
                  onChanged: (v) => onChanged((v / pas).round() * pas),
                ),
              ),
              IconButton(
                icon: const Icon(LucideIcons.plus),
                tooltip: 'Plus $pas g',
                onPressed:
                    grammes >= max ? null : () => onChanged(grammes + pas),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Nutrient extends StatelessWidget {
  const _Nutrient({
    required this.value,
    required this.label,
    required this.color,
  });

  final double? value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(
            value == null ? '—' : '${value!.toStringAsFixed(1)} g',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Pastille unique, pour les listes.
class NutriScoreBadge extends StatelessWidget {
  const NutriScoreBadge({required this.grade, super.key});

  final String? grade;

  @override
  Widget build(BuildContext context) {
    if (grade == null) {
      return const SizedBox.shrink();
    }
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.nutriscore[grade] ?? AppColors.textSecondary,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        grade!.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// L'échelle A à E, la lettre du produit étant seule en pleine couleur,
/// comme dans la maquette 05.
class NutriScoreScale extends StatelessWidget {
  const NutriScoreScale({required this.grade, super.key});

  final String? grade;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final letter in const <String>['a', 'b', 'c', 'd', 'e'])
          _Letter(letter: letter, active: letter == grade),
      ],
    );
  }
}

class _Letter extends StatelessWidget {
  const _Letter({required this.letter, required this.active});

  final String letter;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.nutriscore[letter]!;
    final size = active ? 34.0 : 28.0;
    return Container(
      width: size,
      height: size,
      margin: const EdgeInsets.only(left: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? color : color.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        letter.toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontSize: active ? 17 : 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
