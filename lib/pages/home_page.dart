import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../format.dart';
import '../main.dart';
import 'recipes_page.dart';
import 'stats_page.dart';
import 'weekly_menu_page.dart';
import '../widgets/meal_sheet.dart';
import 'add_food_page.dart';
import 'menu_page.dart';
import 'water_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onNavigate});

  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final totals = state.totals;
    final targetKcal = (state.target['kcal'] as num?) ?? 0;

    return RefreshIndicator(
      onRefresh: state.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _ExpiryAlertCard(),
          const SizedBox(height: 12),
          _WaterCard(onOpen: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WaterPage()))),
          const SizedBox(height: 12),
          _SummaryCard(kcal: (totals['kcal'] as num?) ?? 0, targetKcal: targetKcal),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Shortcut(
                  icon: Icons.kitchen_outlined,
                  title: 'Dispensa',
                  subtitle: '${state.pantryCount} alimenti',
                  onTap: () => onNavigate(1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Shortcut(
                  icon: Icons.shopping_cart_outlined,
                  title: 'Spesa',
                  subtitle: '${state.shoppingItems.length} voci · ${state.lowCount} sotto scorta',
                  onTap: () => onNavigate(3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddFoodPage()),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Prodotto'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => showAddMealSheet(context),
                  icon: const Icon(Icons.restaurant_outlined),
                  label: const Text('Pasto'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Shortcut(
                  icon: Icons.menu_book_outlined,
                  title: 'Ricette',
                  subtitle: 'Gestisci e cucina',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecipesPage())),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Shortcut(
                  icon: Icons.calendar_view_week_outlined,
                  title: 'Settimana',
                  subtitle: 'Menu 7 giorni',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WeeklyMenuPage())),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Shortcut(
                  icon: Icons.bar_chart_outlined,
                  title: 'Statistiche',
                  subtitle: 'Grafici settimanali',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StatsPage())),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Shortcut(
                  icon: Icons.download_outlined,
                  title: 'Esporta',
                  subtitle: 'Backup dati',
                  onTap: () => _exportData(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const _MenuCard(),
          const SizedBox(height: 20),
          _DiaryCard(onOpenDiary: () => onNavigate(2)),
        ],
      ),
    );
  }
}

Future<void> _exportData(BuildContext context) async {
  final state = AppScope.of(context);
  try {
    final bytes = await state.api.backup();
    if (kIsWeb) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup scaricato.')),
        );
      }
      return;
    }
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/spesa-backup.db');
    await file.writeAsBytes(bytes);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Backup salvato in: ${file.path}')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Errore export: $e')),
      );
    }
  }
}

class _ExpiryAlertCard extends StatelessWidget {
  const _ExpiryAlertCard();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final expiring = state.foods.whereType<Map<String, dynamic>>().where((food) {
      final days = food['days_to_expiry'];
      final stock = (food['stock_g'] as num?) ?? 0;
      return stock > 0 && days != null && (days as num) <= 3;
    }).toList();

    if (expiring.isEmpty) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.warning_amber_outlined, color: scheme.onErrorContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'In scadenza',
                    style: TextStyle(
                      color: scheme.onErrorContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final food in expiring)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '${food['name']} — ${food['days_to_expiry'] == 0 ? 'scade oggi' : 'scade tra ${food['days_to_expiry']} giorni'}',
                  style: TextStyle(color: scheme.onErrorContainer, fontSize: 13),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WaterCard extends StatelessWidget {
  const _WaterCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final water = state.water;
    final total = (water['total_ml'] as num?) ?? 0;
    final goal = (water['goal_ml'] as num?) ?? 2000;
    final glass = (water['glass_ml'] as num?) ?? 250;
    final bottle = (water['bottle_ml'] as num?) ?? 500;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              width: 92,
              height: 92,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 92,
                    height: 92,
                    child: CircularProgressIndicator(
                      value: ratio(total, goal),
                      strokeWidth: 8,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${(ratio(total, goal) * 100).round()}%', style: Theme.of(context).textTheme.titleMedium),
                      Text('acqua', style: Theme.of(context).textTheme.labelSmall),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${mlText(total)} di ${mlText(goal)}', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.add, size: 18),
                        label: Text(mlText(glass)),
                        onPressed: () => state.addWater(glass),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.add, size: 18),
                        label: Text(mlText(bottle)),
                        onPressed: () => state.addWater(bottle),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(onPressed: onOpen, child: const Text('Dettagli')),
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

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.kcal, required this.targetKcal});

  final num kcal;
  final num targetKcal;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final totals = state.totals;
    final target = state.target;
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
                  child: Text('La giornata', style: Theme.of(context).textTheme.titleMedium),
                ),
                Text(
                  targetKcal > 0 ? '${amountText(kcal)} / ${amountText(targetKcal)} kcal' : '${amountText(kcal)} kcal',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: ratio(kcal, targetKcal),
                minHeight: 10,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 12),
            _MacroRow(label: 'Proteine', value: totals['protein'], goal: target['protein']),
            _MacroRow(label: 'Carboidrati', value: totals['carbs'], goal: target['carbs']),
            _MacroRow(label: 'Grassi', value: totals['fat'], goal: target['fat']),
          ],
        ),
      ),
    );
  }
}

class _MacroRow extends StatelessWidget {
  const _MacroRow({required this.label, required this.value, required this.goal});

  final String label;
  final dynamic value;
  final dynamic goal;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final amount = (value as num?) ?? 0;
    final limit = (goal as num?) ?? 0;

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          SizedBox(width: 96, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: ratio(amount, limit),
                minHeight: 6,
                backgroundColor: scheme.surfaceContainerHighest,
                color: scheme.secondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 78,
            child: Text(
              limit > 0 ? '${amountText(amount)}/${amountText(limit)} g' : '${amountText(amount)} g',
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final meals = state.menuMeals.whereType<Map<String, dynamic>>().toList();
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
                  child: Text('Menu del giorno', style: Theme.of(context).textTheme.titleMedium),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MenuPage()),
                  ),
                  child: const Text('Apri'),
                ),
              ],
            ),
            if (meals.isEmpty)
              Text('Nessuna proposta.', style: TextStyle(color: scheme.onSurfaceVariant))
            else
              for (final meal in meals)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(child: Text(mealName('${meal['meal']}'))),
                      Text(
                        meal['plan'] == null
                            ? 'da generare'
                            : '~${amountText((meal['plan']['kcal'] as num?) ?? 0)} kcal',
                        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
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

class _DiaryCard extends StatelessWidget {
  const _DiaryCard({required this.onOpenDiary});

  final VoidCallback onOpenDiary;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final entries = state.entries.whereType<Map<String, dynamic>>().toList();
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
                  child: Text('Nel piatto oggi', style: Theme.of(context).textTheme.titleMedium),
                ),
                TextButton(onPressed: onOpenDiary, child: const Text('Diario')),
              ],
            ),
            const SizedBox(height: 4),
            if (entries.isEmpty)
              Text('Nessun pasto. Aggiungine uno per iniziare.', style: TextStyle(color: scheme.onSurfaceVariant))
            else
              for (final meal in mealKeys)
                ..._mealBlock(context, state, entries, meal),
          ],
        ),
      ),
    );
  }

  List<Widget> _mealBlock(BuildContext context, dynamic state, List<Map<String, dynamic>> entries, String meal) {
    final rows = entries.where((entry) => entry['meal'] == meal).toList();
    if (rows.isEmpty) return const [];

    final scheme = Theme.of(context).colorScheme;
    return [
      const SizedBox(height: 10),
      Text(mealName(meal).toUpperCase(), style: TextStyle(fontSize: 11, letterSpacing: 0.8, color: scheme.primary)),
      const SizedBox(height: 2),
      for (final entry in rows)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${entry['name']}'),
                    Text(
                      '${gramsText((entry['grams'] as num?) ?? 0)} · ${amountText(kcalOf(entry))} kcal',
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Togli dal diario',
                visualDensity: VisualDensity.compact,
                onPressed: () => state.removeMeal(entry['id'] as int),
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
        ),
    ];
  }
}
