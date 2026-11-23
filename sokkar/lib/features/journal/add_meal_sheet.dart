import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../models/food_product.dart';
import '../../models/meal.dart';
import '../../widgets/app_card.dart';

/// Saisie d'un repas (F4).
///
/// Le patient décrit son repas en texte libre. Il peut aussi piocher dans la
/// base d'aliments embarquée : chaque produit ajouté apporte ses glucides
/// pour la portion choisie, ce qui rend l'estimation vérifiable.
class AddMealSheet extends StatefulWidget {
  const AddMealSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.background,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => const AddMealSheet(),
      );

  @override
  State<AddMealSheet> createState() => _AddMealSheetState();
}

class _AddMealSheetState extends State<AddMealSheet> {
  final _description = TextEditingController();
  final _search = TextEditingController();
  final _added = <_Portion>[];
  List<FoodProduct> _results = const <FoodProduct>[];

  @override
  void dispose() {
    _description.dispose();
    _search.dispose();
    super.dispose();
  }

  double get _carbs =>
      _added.fold<double>(0, (sum, p) => sum + p.carbs);

  void _runSearch(String query) {
    final foods = AppScope.of(context).foods;
    setState(() {
      _results = query.trim().length < 2
          ? const <FoodProduct>[]
          : foods.search(query, limit: 8);
    });
  }

  void _add(FoodProduct product) {
    setState(() {
      _added.add(_Portion(product: product, grams: 100));
      _results = const <FoodProduct>[];
      _search.clear();
      final text = _description.text.trim();
      _description.text =
          text.isEmpty ? product.name : '$text, ${product.name}';
    });
  }

  Future<void> _save() async {
    if (_description.text.trim().isEmpty) {
      return;
    }
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    final now = DateTime.now();
    await state.addMeal(
      Meal(
        description: _description.text.trim(),
        eatenAt: now,
        label: Meal.labelFromHour(now),
        estimatedCarbsG: _added.isEmpty ? null : _carbs.roundToDouble(),
      ),
    );
    if (mounted) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Noter un repas',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Votre repas',
                hintText: 'Couscous aux légumes, un verre d’eau',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _search,
              decoration: const InputDecoration(
                labelText: 'Chercher un aliment (facultatif)',
                prefixIcon: Icon(LucideIcons.search),
              ),
              onChanged: _runSearch,
            ),
            for (final product in _results)
              ListTile(
                dense: true,
                title: Text(product.displayName),
                subtitle: Text(
                  '${product.carbs100g.toStringAsFixed(1)} g de glucides '
                  'pour 100 g',
                ),
                trailing: const Icon(LucideIcons.circlePlus,
                    color: AppColors.green),
                onTap: () => _add(product),
              ),
            if (_added.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              for (var i = 0; i < _added.length; i++)
                _PortionRow(
                  portion: _added[i],
                  onGrams: (g) => setState(() => _added[i].grams = g),
                  onRemove: () => setState(() => _added.removeAt(i)),
                ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.navy,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '≈ ${_carbs.round()} g de glucides',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      AppStrings.mealEstimateNotice,
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              style: AppTheme.confirmButton,
              onPressed:
                  _description.text.trim().isEmpty ? null : _save,
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Portion {
  _Portion({required this.product, required this.grams});

  final FoodProduct product;
  int grams;

  double get carbs => product.carbs100g * grams / 100;
}

class _PortionRow extends StatelessWidget {
  const _PortionRow({
    required this.portion,
    required this.onGrams,
    required this.onRemove,
  });

  final _Portion portion;
  final ValueChanged<int> onGrams;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    portion.product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${portion.grams} g · '
                    '≈ ${portion.carbs.round()} g de glucides',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(LucideIcons.minus),
              onPressed: portion.grams <= 10
                  ? null
                  : () => onGrams(portion.grams - 10),
            ),
            IconButton(
              icon: const Icon(LucideIcons.plus),
              onPressed: portion.grams >= 500
                  ? null
                  : () => onGrams(portion.grams + 10),
            ),
            IconButton(
              icon: const Icon(LucideIcons.x, color: AppColors.alert),
              onPressed: onRemove,
            ),
          ],
        ),
    );
  }
}
