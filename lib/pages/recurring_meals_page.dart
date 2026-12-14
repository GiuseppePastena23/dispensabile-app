import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../main.dart';

const _mealLabels = <String, String>{
  'colazione': 'Colazione',
  'pranzo': 'Pranzo',
  'cena': 'Cena',
  'spuntino': 'Spuntino',
};

class RecurringMealsPage extends StatefulWidget {
  const RecurringMealsPage({super.key});

  @override
  State<RecurringMealsPage> createState() => _RecurringMealsPageState();
}

class _RecurringMealsPageState extends State<RecurringMealsPage> {
  final Map<String, Map<String, dynamic>> _templates = <String, Map<String, dynamic>>{};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = AppScope.of(context);
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final list = await state.api.templates();
      _templates.clear();
      for (final t in list.whereType<Map<String, dynamic>>()) {
        _templates['${t['meal']}'] = t;
      }
      setState(() => loading = false);
    } on ApiException catch (e) {
      setState(() {
        error = e.message;
        loading = false;
      });
    }
  }

  Future<void> _toggle(String meal, bool active) async {
    final state = AppScope.of(context);
    try {
      final t = await state.api.setTemplateActive(meal, active);
      setState(() => _templates[meal] = t);
    } on ApiException catch (e) {
      setState(() => error = e.message);
    }
  }

  Future<void> _removeItem(int id, String meal) async {
    final state = AppScope.of(context);
    try {
      await state.api.removeTemplateItem(id);
      await _load();
    } on ApiException catch (e) {
      setState(() => error = e.message);
    }
  }

  Future<void> _addItem(String meal) async {
    final state = AppScope.of(context);
    final foods = state.foods.whereType<Map<String, dynamic>>().toList();
    final recipes = state.recipes.whereType<Map<String, dynamic>>().toList();
    if (foods.isEmpty && recipes.isEmpty) return;

    final search = TextEditingController();
    final chosen = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => DefaultTabController(
        length: 2,
        child: StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final query = search.text.trim().toLowerCase();
            final foundFoods = foods
                .where((food) => query.isEmpty || '${food['name']}'.toLowerCase().contains(query))
                .toList();
            final foundRecipes = recipes
                .where((r) => query.isEmpty || '${r['name']}'.toLowerCase().contains(query))
                .toList();
            return SizedBox(
              height: 460,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: search,
                      decoration: const InputDecoration(hintText: 'Cerca', prefixIcon: Icon(Icons.search)),
                      onChanged: (_) => setSheetState(() {}),
                    ),
                  ),
                  const TabBar(tabs: [Tab(text: 'Alimenti'), Tab(text: 'Ricette')]),
                  Expanded(
                    child: TabBarView(
                      children: [
                        ListView.builder(
                          itemCount: foundFoods.length,
                          itemBuilder: (context, index) {
                            final food = foundFoods[index];
                            return ListTile(
                              title: Text('${food['name']}'),
                              onTap: () => Navigator.of(sheetContext).pop({'isRecipe': false, 'data': food}),
                            );
                          },
                        ),
                        ListView.builder(
                          itemCount: foundRecipes.length,
                          itemBuilder: (context, index) {
                            final recipe = foundRecipes[index];
                            return ListTile(
                              title: Text('${recipe['name']}'),
                              onTap: () => Navigator.of(sheetContext).pop({'isRecipe': true, 'data': recipe}),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    search.dispose();
    if (chosen == null || !mounted) return;

    final item = chosen['data'] as Map<String, dynamic>;
    final isRecipe = chosen['isRecipe'] as bool;

    final grams = TextEditingController(text: '100');
    final amount = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${item['name']}'),
        content: TextField(
          controller: grams,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Grammi'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Annulla')),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(double.tryParse(grams.text.replaceAll(',', '.')) ?? 0),
            child: const Text('Aggiungi'),
          ),
        ],
      ),
    );
    grams.dispose();
    if (amount == null || amount <= 0) return;
    if (!mounted) return;

    try {
      await AppScope.of(context).api.addTemplateItem(
        meal,
        foodId: isRecipe ? null : item['id'] as int,
        recipeId: isRecipe ? item['id'] as int : null,
        grams: amount,
      );
      await _load();
    } on ApiException catch (e) {
      setState(() => error = e.message);
    }
  }

  Future<void> _applyAll() async {
    final state = AppScope.of(context);
    try {
      await state.api.applyTemplates();
      await state.refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pasti ricorrenti aggiunti al diario.')),
        );
      }
    } on ApiException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pasti ricorrenti'),
        actions: [
          IconButton(
            tooltip: 'Aggiungi al diario oggi',
            icon: const Icon(Icons.playlist_add_check),
            onPressed: _applyAll,
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(error!, style: TextStyle(color: scheme.error)),
                  ),
                Text(
                  'Questi alimenti vengono aggiunti al diario ogni giorno per il pasto scelto.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                for (final meal in ['colazione', 'pranzo', 'cena', 'spuntino']) ...[
                  _MealTemplateCard(
                    meal: meal,
                    label: _mealLabels[meal]!,
                    template: _templates[meal],
                    onToggle: (v) => _toggle(meal, v),
                    onAdd: () => _addItem(meal),
                    onRemove: (id) => _removeItem(id, meal),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class _MealTemplateCard extends StatelessWidget {
  const _MealTemplateCard({
    required this.meal,
    required this.label,
    required this.template,
    required this.onToggle,
    required this.onAdd,
    required this.onRemove,
  });

  final String meal;
  final String label;
  final Map<String, dynamic>? template;
  final ValueChanged<bool> onToggle;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = (template?['items'] as List<dynamic>?)?.whereType<Map<String, dynamic>>().toList() ?? <Map<String, dynamic>>[];
    final active = template?['active'] == true;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(label),
              subtitle: Text(active ? 'Attivo' : 'Disattivato'),
              value: active,
              onChanged: onToggle,
            ),
            if (items.isEmpty)
              Text('Nessun alimento.', style: TextStyle(color: scheme.onSurfaceVariant))
            else
              for (final item in items)
                Row(
                  children: [
                    Expanded(child: Text('${item['name']} · ${gramsText((item['grams'] as num?) ?? 0)}')),
                    IconButton(
                      tooltip: 'Togli',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => onRemove(item['id'] as int),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Aggiungi alimento'),
            ),
          ],
        ),
      ),
    );
  }
}
