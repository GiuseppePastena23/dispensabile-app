import 'package:flutter/material.dart';

import '../format.dart';
import '../main.dart';
import '../state.dart';

Future<void> showAddMealSheet(BuildContext context, {String? initialMeal}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _MealSheet(initialMeal: initialMeal),
  );
}

class _MealSheet extends StatefulWidget {
  const _MealSheet({this.initialMeal});

  final String? initialMeal;

  @override
  State<_MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends State<_MealSheet> {
  late String meal = widget.initialMeal ?? 'pranzo';
  final search = TextEditingController();
  final grams = TextEditingController(text: '100');
  Map<String, dynamic>? selected;
  bool selectedIsRecipe = false;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    search.dispose();
    grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final query = search.text.trim().toLowerCase();
    final foods = state.foods
        .whereType<Map<String, dynamic>>()
        .where((food) => query.isEmpty || '${food['name']}'.toLowerCase().contains(query))
        .toList();
    final inPantry = foods.where((food) => (food['stock_g'] as num? ?? 0) > 0).toList();
    final archived = foods.where((food) => (food['stock_g'] as num? ?? 0) <= 0).toList();
    final recipes = state.recipes
        .whereType<Map<String, dynamic>>()
        .where((r) => query.isEmpty || '${r['name']}'.toLowerCase().contains(query))
        .toList();

    return DefaultTabController(
      length: 3,
      child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Aggiungi un pasto', style: Theme.of(context).textTheme.titleLarge),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final key in mealKeys)
                    ButtonSegment(value: key, label: Text(mealName(key))),
                ],
                selected: {meal},
                onSelectionChanged: (value) => setState(() => meal = value.first),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: search,
                decoration: const InputDecoration(
                  hintText: 'Cerca',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 8),
            const TabBar(tabs: [Tab(text: 'In dispensa'), Tab(text: 'In archivio'), Tab(text: 'Ricette')]),
            Expanded(
              child: TabBarView(
                children: [
                  _foodList(inPantry, false),
                  _foodList(archived, false),
                  _recipeList(recipes),
                ],
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: grams,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Grammi'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: selected == null || saving ? null : () => save(state),
                      child: saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text('Aggiungi a ${mealName(meal).toLowerCase()}'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _foodList(List<Map<String, dynamic>> items, bool archived) {
    if (items.isEmpty) return const Center(child: Text('Nessun alimento trovato.'));
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 4),
      itemBuilder: (context, index) {
        final food = items[index];
        final active = !selectedIsRecipe && selected?['id'] == food['id'];
        return ListTile(
          selected: active,
          selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
          title: Text('${food['name']}'),
          subtitle: Text('In dispensa: ${gramsText((food['stock_g'] as num?) ?? 0)}'),
          onTap: () => setState(() {
            selected = food;
            selectedIsRecipe = false;
          }),
        );
      },
    );
  }

  Widget _recipeList(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return const Center(child: Text('Nessuna ricetta trovata.'));
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 4),
      itemBuilder: (context, index) {
        final recipe = items[index];
        final active = selectedIsRecipe && selected?['id'] == recipe['id'];
        return ListTile(
          selected: active,
          selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
          title: Text('${recipe['name']}'),
          subtitle: Text('Resa: ${gramsText((recipe['yield_g'] as num?) ?? 0)} g'),
          onTap: () => setState(() {
            selected = recipe;
            selectedIsRecipe = true;
          }),
        );
      },
    );
  }

  Future<void> save(AppState state) async {
    final item = selected;
    final amount = double.tryParse(grams.text.replaceAll(',', '.'));
    if (item == null) return;
    if (amount == null || amount <= 0) {
      setState(() => error = 'Scrivi i grammi.');
      return;
    }

    setState(() {
      saving = true;
      error = null;
    });
    final ok = await state.addMeal(
      meal: meal,
      foodId: selectedIsRecipe ? null : item['id'] as int,
      recipeId: selectedIsRecipe ? item['id'] as int : null,
      grams: amount,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        saving = false;
        error = state.error ?? 'Non sono riuscito ad aggiungere il pasto.';
      });
    }
  }
}
