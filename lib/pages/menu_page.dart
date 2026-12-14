import 'package:flutter/material.dart';

import '../format.dart';
import '../main.dart';

class MenuPage extends StatelessWidget {
  const MenuPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final meals = state.menuMeals.whereType<Map<String, dynamic>>().toList();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Menu del giorno')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            'Il menu nasce dai prodotti in dispensa e dai loro tag. Un prodotto segnato solo per la colazione non finisce a pranzo.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          const _SettingsCard(),
          const SizedBox(height: 12),
          if (meals.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Il server non mi ha dato il menu. Riprova più tardi.'),
              ),
            )
          else
            for (final meal in meals) ...[
              _MealCard(meal: meal),
              const SizedBox(height: 12),
            ],
          const _BreakfastCard(),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatefulWidget {
  const _SettingsCard();

  @override
  State<_SettingsCard> createState() => _SettingsCardState();
}

class _SettingsCardState extends State<_SettingsCard> {
  final min = TextEditingController();
  final max = TextEditingController();
  bool filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!filled) {
      final settings = AppScope.of(context).menuSettings;
      min.text = amountText((settings['proteinMin'] as num?) ?? 30);
      max.text = amountText((settings['proteinMax'] as num?) ?? 40);
      filled = true;
    }
  }

  @override
  void dispose() {
    min.dispose();
    max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final settings = state.menuSettings;
    final meals = (settings['meals'] as List<dynamic>?)?.map((meal) => '$meal').toList() ?? mealKeys;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Come genero il menu', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Scegli i pasti della giornata. Il resto si divide sulle calorie che restano.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final tag in mealKeys)
                  FilterChip(
                    label: Text(mealName(tag)),
                    selected: meals.contains(tag),
                    onSelected: (on) {
                      final next = [...meals];
                      if (on) {
                        if (!next.contains(tag)) next.add(tag);
                      } else {
                        next.remove(tag);
                      }
                      if (next.isEmpty) return;
                      state.saveMenuSettings({'meals': next});
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Prima la dispensa'),
              subtitle: const Text('L\'archivio entra solo se in dispensa non c\'è niente'),
              value: settings['preferStock'] != false,
              onChanged: (value) => state.saveMenuSettings({'preferStock': value}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Conta la colazione automatica'),
              subtitle: const Text('Le sue calorie si tolgono dal resto della giornata'),
              value: settings['useBreakfast'] != false,
              onChanged: (value) => state.saveMenuSettings({'useBreakfast': value}),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: min,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Proteine min (g)'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: max,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Proteine max (g)'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Salva le proteine',
                  onPressed: () {
                    final low = double.tryParse(min.text.replaceAll(',', '.'));
                    final high = double.tryParse(max.text.replaceAll(',', '.'));
                    if (low == null || high == null) return;
                    state.saveMenuSettings({'proteinMin': low, 'proteinMax': high});
                  },
                  icon: const Icon(Icons.check),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Pranzo e cena stanno dentro questa forbice. La colazione e lo spuntino seguono la loro parte.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _MealCard extends StatelessWidget {
  const _MealCard({required this.meal});

  final Map<String, dynamic> meal;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final key = '${meal['meal']}';
    final enabled = meal['enabled'] != false;
    final plan = meal['plan'] as Map<String, dynamic>?;
    final items = (plan?['items'] as List<dynamic>?)?.whereType<Map<String, dynamic>>().toList() ?? [];
    final target = (meal['target_kcal'] as num?) ?? 0;
    final targetProtein = (meal['target_protein'] as num?) ?? 0;
    final targetFat = (meal['target_fat'] as num?) ?? 0;
    final inDiary = state.entries
        .whereType<Map<String, dynamic>>()
        .where((entry) => entry['meal'] == key)
        .where((entry) => entry['source'] == 'menu')
        .toList();
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(mealName(key), style: Theme.of(context).textTheme.titleMedium),
                ),
                if (!enabled)
                  Text('Spento', style: TextStyle(color: scheme.onSurfaceVariant))
                else if (target > 0)
                  Text(
                    '~${amountText(target)} kcal · ${amountText(targetProtein)} g proteine',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
              ],
            ),
            if (!enabled)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Questo pasto è spento nelle impostazioni qui sopra.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              )
            else ...[
              const SizedBox(height: 8),
              if (items.isEmpty)
                Text('Nessuna proposta.', style: TextStyle(color: scheme.onSurfaceVariant))
              else
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(child: Text('${item['name']}')),
                        Text(
                          '${gramsText((item['grams'] as num?) ?? 0)} · ${amountText((item['kcal'] as num?) ?? 0)} kcal\n'
                          '${categoryName('${item['category']}')} · ${macrosLine(item['protein'] as num?, item['carbs'] as num?, item['fat'] as num?)}',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
              if (items.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Totale ${amountText((plan?['kcal'] as num?) ?? 0)} kcal · '
                  '${amountText((plan?['protein'] as num?) ?? 0)} g proteine · '
                  '${amountText((plan?['carbs'] as num?) ?? 0)} g carboidrati · '
                  '${amountText((plan?['fat'] as num?) ?? 0)} g grassi',
                  style: TextStyle(fontSize: 12, color: scheme.primary),
                ),
                if (targetFat > 0)
                  Text(
                    'Obiettivo: ${amountText(target)} kcal · ${amountText(targetProtein)} g proteine · ${amountText(targetFat)} g grassi',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
              ],
              if (inDiary.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Già nel diario: ${inDiary.map((entry) => entry['name']).join(', ')}',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: state.busy ? null : () => state.generateMenu(key),
                    icon: const Icon(Icons.auto_awesome, size: 18),
                    label: Text(items.isEmpty ? 'Genera' : 'Rigenera'),
                  ),
                  TextButton.icon(
                    onPressed: items.isEmpty || state.busy ? null : () => state.applyMenu(key),
                    icon: const Icon(Icons.playlist_add_check, size: 18),
                    label: const Text('Aggiungi al diario'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BreakfastCard extends StatelessWidget {
  const _BreakfastCard();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final items = state.breakfastItems.whereType<Map<String, dynamic>>().toList();
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Colazione automatica'),
              subtitle: const Text('Ogni mattina mette questi alimenti nel diario, una volta sola.'),
              value: state.breakfastActive,
              onChanged: (value) => state.setBreakfastActive(value),
            ),
            if (items.isEmpty)
              Text('Nessun alimento. Aggiungine uno.', style: TextStyle(color: scheme.onSurfaceVariant))
            else
              for (final item in items)
                Row(
                  children: [
                    Expanded(
                      child: Text('${item['name']} · ${gramsText((item['grams'] as num?) ?? 0)}'),
                    ),
                    IconButton(
                      tooltip: 'Togli dalla colazione',
                      visualDensity: VisualDensity.compact,
                      onPressed: state.busy ? null : () => state.removeBreakfastItem(item['id'] as int),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _addItem(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Aggiungi alimento'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addItem(BuildContext context) async {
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
                      decoration: const InputDecoration(
                        hintText: 'Cerca',
                        prefixIcon: Icon(Icons.search),
                      ),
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
    if (chosen == null || !context.mounted) return;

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
            onPressed: () => Navigator.of(dialogContext).pop(
              double.tryParse(grams.text.replaceAll(',', '.')) ?? 0,
            ),
            child: const Text('Aggiungi'),
          ),
        ],
      ),
    );
    grams.dispose();
    if (amount == null || amount <= 0) return;
    await state.addBreakfastItem(
      foodId: isRecipe ? null : item['id'] as int,
      recipeId: isRecipe ? item['id'] as int : null,
      grams: amount,
    );
  }
}
