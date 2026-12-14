import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../main.dart';
import 'recipe_edit_page.dart';

enum _RecipeSort { name, kcal, protein }

class RecipesPage extends StatefulWidget {
  const RecipesPage({super.key});

  @override
  State<RecipesPage> createState() => _RecipesPageState();
}

class _RecipesPageState extends State<RecipesPage> {
  List<dynamic> recipes = <dynamic>[];
  bool loading = true;
  String? error;
  _RecipeSort sort = _RecipeSort.name;

  List<Map<String, dynamic>> get _sorted {
    final list = recipes.whereType<Map<String, dynamic>>().toList();
    Map<String, dynamic> per100(Map<String, dynamic> r) =>
        (r['per100'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    switch (sort) {
      case _RecipeSort.name:
        list.sort((a, b) => '${a['name']}'.toLowerCase().compareTo('${b['name']}'.toLowerCase()));
      case _RecipeSort.kcal:
        list.sort((a, b) => ((per100(b)['kcal'] as num?) ?? 0).compareTo((per100(a)['kcal'] as num?) ?? 0));
      case _RecipeSort.protein:
        list.sort((a, b) => ((per100(b)['protein'] as num?) ?? 0).compareTo((per100(a)['protein'] as num?) ?? 0));
    }
    return list;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = AppScope.of(context);
    try {
      final list = await state.api.recipes();
      setState(() {
        recipes = list;
        loading = false;
        error = null;
      });
    } on ApiException catch (e) {
      setState(() {
        error = e.message;
        loading = false;
      });
    }
  }

  Future<void> _create() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const RecipeEditPage()),
    );
    if (changed == true) await _load();
  }

  Future<void> _edit(Map<String, dynamic> recipe) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => RecipeEditPage(recipe: recipe)),
    );
    if (changed == true) await _load();
  }

  Future<void> _cook(Map<String, dynamic> recipe) async {
    final state = AppScope.of(context);
    final yieldG = (recipe['yield_g'] as num?)?.toDouble() ?? 100.0;
    final ctrl = TextEditingController(text: yieldG.toStringAsFixed(0));
    final grams = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cucina "${recipe['name']}"'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Grammi da cucinare (resa ${yieldG.toStringAsFixed(0)} g)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text.replaceAll(',', '.'))),
            child: const Text('Cucina'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (grams == null || grams <= 0) return;
    try {
      await state.api.cookRecipe(recipe['id'] as int, grams: grams);
      await state.refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ricetta "${recipe['name']}" cucinata (${grams.toStringAsFixed(0)} g). Ingredienti scalati.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> recipe) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminare la ricetta?'),
        content: Text('Tolgo "${recipe['name']}" dalle ricette.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Elimina')),
        ],
      ),
    );
    if (confirmed != true) return;
    final state = AppScope.of(context);
    try {
      await state.api.deleteRecipe(recipe['id'] as int);
      await _load();
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ricette'),
        actions: [
          PopupMenuButton<_RecipeSort>(
            icon: const Icon(Icons.sort),
            tooltip: 'Ordina',
            onSelected: (value) => setState(() => sort = value),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _RecipeSort.name, child: Text('Per nome')),
              PopupMenuItem(value: _RecipeSort.kcal, child: Text('Per calorie')),
              PopupMenuItem(value: _RecipeSort.protein, child: Text('Per proteine')),
            ],
          ),
          IconButton(onPressed: _create, icon: const Icon(Icons.add), tooltip: 'Nuova ricetta'),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Text(error!, style: TextStyle(color: scheme.error)))
              : recipes.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text('Nessuna ricetta. Creane una con il tasto +.', textAlign: TextAlign.center),
                      ),
                    )
                  : Builder(
                      builder: (context) {
                        final shown = _sorted;
                        return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: shown.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final r = shown[index];
                        final per100 = (r['per100'] as Map<String, dynamic>?) ?? <String, dynamic>{};
                        return Card(
                          child: ListTile(
                            title: Text('${r['name']}'),
                            subtitle: Text(
                              'Resa ${amountText(r['yield_g'] as num?)} g · '
                              '${amountText(per100['kcal'] as num?)} kcal · '
                              '${macrosLine(per100['protein'] as num?, per100['carbs'] as num?, per100['fat'] as num?)} / 100 g',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Modifica',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _edit(r),
                                ),
                                IconButton(
                                  tooltip: 'Cucina',
                                  icon: const Icon(Icons.restaurant),
                                  onPressed: () => _cook(r),
                                ),
                                IconButton(
                                  tooltip: 'Elimina',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _delete(r),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                        );
                      },
                    ),
    );
  }
}
