import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../main.dart';

class RecipesPage extends StatefulWidget {
  const RecipesPage({super.key});

  @override
  State<RecipesPage> createState() => _RecipesPageState();
}

class _RecipesPageState extends State<RecipesPage> {
  List<dynamic> recipes = <dynamic>[];
  bool loading = true;
  String? error;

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
    final nameCtrl = TextEditingController();
    final yieldCtrl = TextEditingController(text: '100');
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuova ricetta'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nome')),
            const SizedBox(height: 8),
            TextField(controller: yieldCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Resa (g)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(ctx, {'name': nameCtrl.text.trim(), 'yield': yieldCtrl.text.trim()}), child: const Text('Crea')),
        ],
      ),
    );
    nameCtrl.dispose();
    yieldCtrl.dispose();
    if (result == null || (result['name'] as String).isEmpty) return;

    final state = AppScope.of(context);
    try {
      await state.api.createRecipe({'name': result['name'], 'yieldG': double.tryParse(result['yield'] as String) ?? 100});
      await _load();
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  Future<void> _cook(Map<String, dynamic> recipe) async {
    final state = AppScope.of(context);
    try {
      await state.api.cookRecipe(recipe['id'] as int);
      await state.refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ricetta "${recipe['name']}" cucinata. Ingredienti scalati.')),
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
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: recipes.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final r = recipes[index] as Map<String, dynamic>;
                        return Card(
                          child: ListTile(
                            title: Text('${r['name']}'),
                            subtitle: Text('Resa: ${r['yield_g']} g'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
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
                    ),
    );
  }
}
