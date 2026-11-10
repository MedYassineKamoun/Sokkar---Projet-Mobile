import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import '../../data/food_repository.dart';
import '../../models/food_product.dart';
import '../../models/patient_profile.dart';

/// Écran 05 : fiche d'un produit (F5).
///
/// La caméra n'est pas encore branchée : le code-barres se saisit à la main
/// ou le produit se cherche par son nom. La recherche tape dans la base
/// embarquée, donc sans connexion.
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

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final selected = _selected;

    return Scaffold(
      appBar: AppBar(title: const Text('Chercher un produit')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            TextField(
              controller: _query,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Nom du produit ou code-barres',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: _search,
            ),
            const SizedBox(height: 8),
            Text(
              '${state.foods.count} produits dans la base, '
              'source ${state.foods.source}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (selected != null)
              _ProductSheet(product: selected, profile: state.profile)
            else if (_searched && _results.isEmpty)
              const _NotFound()
            else
              for (final product in _results)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(product.name),
                    subtitle: Text(
                      '${product.brand ?? 'sans marque'} · '
                      '${product.carbs100g.toStringAsFixed(1)} g de glucides '
                      'pour 100 g',
                    ),
                    trailing: _NutriScore(grade: product.nutriscore),
                    onTap: () => setState(() => _selected = product),
                  ),
                ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.infoSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.photo_camera_outlined,
                      color: AppColors.info, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Le scan par la caméra viendra plus tard. En attendant, '
                      'tapez le code-barres ou le nom.',
                      style: Theme.of(context).textTheme.bodySmall,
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

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.alertSurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Produit absent de la base',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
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
class _ProductSheet extends StatelessWidget {
  const _ProductSheet({required this.product, required this.profile});

  final FoodProduct product;
  final PatientProfile? profile;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(product.name,
                              style:
                                  Theme.of(context).textTheme.titleMedium),
                          Text(
                            'Pour 100 g · source Open Food Facts',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    _NutriScore(grade: product.nutriscore),
                  ],
                ),
                const SizedBox(height: 16),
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
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.greenSurface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.auto_awesome,
                  color: AppColors.green, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('Avis de Sokkar',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(advice(product, profile)),
                  ],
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
        ? ' À garder pour une petite portion, plutôt en fin de repas.'
        : ' Il s’intègre facilement à un repas.';

    final prudence = profile?.isOnInsulin ?? false
        ? ' Sous insuline, tenez-en compte dans votre suivi.'
        : '';

    return '${phrases.join(', ')}.$conseil$prudence';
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
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _NutriScore extends StatelessWidget {
  const _NutriScore({required this.grade});

  final String? grade;

  static const _colors = <String, Color>{
    'a': Color(0xFF038141),
    'b': Color(0xFF85BB2F),
    'c': Color(0xFFFECB02),
    'd': Color(0xFFEE8100),
    'e': Color(0xFFE63E11),
  };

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
        color: _colors[grade] ?? AppColors.textSecondary,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        grade!.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
