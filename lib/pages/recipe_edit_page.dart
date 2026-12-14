import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../main.dart';

class RecipeEditPage extends StatefulWidget {
  const RecipeEditPage({super.key, this.recipe});

  final Map<String, dynamic>? recipe;

  @override
  State<RecipeEditPage> createState() => _RecipeEditPageState();
}

class _RecipeEditPageState extends State<RecipeEditPage> {
  late final TextEditingController nameCtrl;
  late final TextEditingController yieldCtrl;
  final List<Map<String, dynamic>> items = <Map<String, dynamic>>[];
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final r = widget.recipe;
    nameCtrl = TextEditingController(text: r == null ? '' : '${r['name']}');
    yieldCtrl = TextEditingController(text: r == null ? '' : '${r['yield_g']}');
    if (r != null) {
      final list = (r['items'] as List<dynamic>?) ?? <dynamic>[];
      for (final it in list.whereType<Map<String, dynamic>>()) {
        items.add(<String, dynamic>{
          'foodId': it['food_id'],
          'recipeId': it['recipe_id'],
          'name': it['name'] ?? 'Ingrediente',
          'grams': it['grams'],
          'macros': it['macros'],
        });
      }
    }
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    yieldCtrl.dispose();
    super.dispose();
  }

  Future<void> _addIngredient() async {
    final state = AppScope.of(context);
    final foods = state.foods.whereType<Map<String, dynamic>>().toList();
    final recipes = state.recipes.whereType<Map<String, dynamic>>().toList();
    final searchCtrl = TextEditingController();
    Map<String, dynamic>? chosen;
    bool isRecipe = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => DefaultTabController(
        length: 2,
        child: StatefulBuilder(
          builder: (ctx, setDialogState) {
            final q = searchCtrl.text.trim().toLowerCase();
            final foundFoods = foods
                .where((f) => q.isEmpty || '${f['name']}'.toLowerCase().contains(q))
                .toList();
            final foundRecipes = recipes
                .where((r) => q.isEmpty || '${r['name']}'.toLowerCase().contains(q))
                .toList();
            return AlertDialog(
              title: const Text('Scegli un ingrediente'),
              content: SizedBox(
                width: double.maxFinite,
                height: 360,
                child: Column(
                  children: [
                    TextField(
                      controller: searchCtrl,
                      decoration: const InputDecoration(hintText: 'Cerca'),
                      onChanged: (_) => setDialogState(() {}),
                    ),
                    const SizedBox(height: 8),
                    const TabBar(tabs: [Tab(text: 'Alimenti'), Tab(text: 'Ricette')]),
                    Expanded(
                      child: TabBarView(
                        children: [
                          ListView.builder(
                            itemCount: foundFoods.length,
                            itemBuilder: (_, i) {
                              final f = foundFoods[i];
                              return ListTile(
                                title: Text('${f['name']}'),
                                onTap: () {
                                  chosen = f;
                                  isRecipe = false;
                                  Navigator.pop(ctx);
                                },
                              );
                            },
                          ),
                          ListView.builder(
                            itemCount: foundRecipes.length,
                            itemBuilder: (_, i) {
                              final r = foundRecipes[i];
                              return ListTile(
                                title: Text('${r['name']}'),
                                onTap: () {
                                  chosen = r;
                                  isRecipe = true;
                                  Navigator.pop(ctx);
                                },
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
              ],
            );
          },
        ),
      ),
    );
    searchCtrl.dispose();
    if (chosen == null) return;

    final gramsCtrl = TextEditingController(text: '100');
    final grams = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${chosen!['name']}'),
        content: TextField(
          controller: gramsCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Grammi'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(ctx, gramsCtrl.text.trim()), child: const Text('Aggiungi')),
        ],
      ),
    );
    gramsCtrl.dispose();
    final value = double.tryParse((grams ?? '').replaceAll(',', '.'));
    if (value == null || value <= 0) return;
    if (!mounted) return;
    setState(() {
      items.add(<String, dynamic>{
        'foodId': isRecipe ? null : chosen!['id'],
        'recipeId': isRecipe ? chosen!['id'] : null,
        'name': chosen!['name'],
        'grams': value,
      });
    });
  }

  Future<void> _save() async {
    final state = AppScope.of(context);
    final title = nameCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => error = 'Scrivi il nome della ricetta.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final payload = <String, dynamic>{
      'name': title,
      'yieldG': double.tryParse(yieldCtrl.text.trim().replaceAll(',', '.')),
      'items': items
          .map((i) => <String, dynamic>{
                'foodId': i['foodId'],
                'recipeId': i['recipeId'],
                'grams': i['grams'],
              })
          .toList(),
    };
    try {
      if (widget.recipe == null) {
        await state.api.createRecipe(payload);
      } else {
        await state.api.updateRecipe(widget.recipe!['id'] as int, payload);
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.recipe == null ? 'Nuova ricetta' : 'Modifica ricetta'),
        actions: [
          IconButton(
            onPressed: saving ? null : _save,
            icon: const Icon(Icons.check),
            tooltip: 'Salva',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nome')),
          const SizedBox(height: 12),
          TextField(
            controller: yieldCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Resa (g) — facoltativa'),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text('Ingredienti', style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: _addIngredient,
                icon: const Icon(Icons.add),
                label: const Text('Aggiungi'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Nessun ingrediente. Aggiungine almeno uno.'),
            )
          else
            for (int i = 0; i < items.length; i++)
              Card(
                child: ListTile(
                  title: Text('${items[i]['name']}'),
                  subtitle: Text(
                    items[i]['macros'] is Map<String, dynamic>
                        ? '${gramsText(items[i]['grams'] as num)} g · ${_macroLine(items[i]['macros'] as Map<String, dynamic>)}'
                        : '${gramsText(items[i]['grams'] as num)} g',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => items.removeAt(i)),
                  ),
                ),
              ),
          if (widget.recipe != null) _RecipeNutrition(recipe: widget.recipe!),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(error!, style: TextStyle(color: scheme.error)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: saving ? null : _save,
            child: saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Salva'),
          ),
        ],
      ),
    );
  }
}

String _macroLine(Map<String, dynamic> macros) =>
    '${amountText(macros['kcal'] as num?)} kcal · ${macrosLine(macros['protein'] as num?, macros['carbs'] as num?, macros['fat'] as num?)}';

class _RecipeNutrition extends StatelessWidget {
  const _RecipeNutrition({required this.recipe});

  final Map<String, dynamic> recipe;

  @override
  Widget build(BuildContext context) {
    final per100 = (recipe['per100'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final totals = (recipe['totals'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final micros = (recipe['micros'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text('Valori della ricetta', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Per 100 g', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                Text(_macroLine(per100), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  'Tutta la ricetta (resa ${amountText(recipe['yield_g'] as num?)} g)',
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
                Text(_macroLine(totals), style: const TextStyle(fontWeight: FontWeight.bold)),
                if (micros.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('Micro-nutrienti (per 100 g)', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      for (final entry in microLabels.entries)
                        if (micros[entry.key] is num)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(entry.value, style: const TextStyle(fontSize: 11)),
                              Text(
                                '${amountText(micros[entry.key] as num)} mg',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ],
                          ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
