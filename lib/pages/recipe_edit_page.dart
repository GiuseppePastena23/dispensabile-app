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
                  subtitle: Text('${gramsText(items[i]['grams'] as num)} g'),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => items.removeAt(i)),
                  ),
                ),
              ),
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
