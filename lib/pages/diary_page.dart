import 'package:flutter/material.dart';

import '../format.dart';
import '../main.dart';
import '../state.dart';
import '../widgets/meal_sheet.dart';

class DiaryPage extends StatelessWidget {
  const DiaryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final entries = state.entries.whereType<Map<String, dynamic>>().toList();
    final totals = state.totals;

    return RefreshIndicator(
      onRefresh: state.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => shiftDay(state, -1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(dayLabel(state.day), style: Theme.of(context).textTheme.titleMedium),
                    if (!state.isToday)
                      TextButton(
                        onPressed: () => state.setDay(dayKey(DateTime.now())),
                        child: const Text('Torna a oggi'),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => shiftDay(state, 1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(child: _Metric(label: 'Calorie', value: '${amountText(totals['kcal'] as num?)}')),
                  Expanded(child: _Metric(label: 'Proteine', value: '${amountText(totals['protein'] as num?)} g')),
                  Expanded(child: _Metric(label: 'Carboidrati', value: '${amountText(totals['carbs'] as num?)} g')),
                  Expanded(child: _Metric(label: 'Grassi', value: '${amountText(totals['fat'] as num?)} g')),
                ],
              ),
            ),
          ),
          if (state.diary['micros'] is Map<String, dynamic>)
            _MicrosCard(micros: state.diary['micros'] as Map<String, dynamic>),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Nessun pasto in questo giorno.')),
            )
          else
            for (final meal in mealKeys)
              ..._mealSection(context, state, entries, meal),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => showAddMealSheet(context),
            icon: const Icon(Icons.add),
            label: const Text('Aggiungi pasto'),
          ),
        ],
      ),
    );
  }

  List<Widget> _mealSection(BuildContext context, dynamic state, List<Map<String, dynamic>> entries, String meal) {
    final rows = entries.where((entry) => entry['meal'] == meal).toList();
    if (rows.isEmpty) return const [];

    final scheme = Theme.of(context).colorScheme;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
        child: Text(
          mealName(meal).toUpperCase(),
          style: TextStyle(fontSize: 11, letterSpacing: 0.8, color: scheme.primary),
        ),
      ),
      Card(
        child: Column(
          children: [
            for (final entry in rows)
              ListTile(
                title: Text('${entry['name']}'),
                subtitle: Text(
                  '${gramsText((entry['grams'] as num?) ?? 0)} · ${amountText(kcalOf(entry))} kcal · '
                  '${macrosLine(macrosOf(entry)['protein'] as num?, macrosOf(entry)['carbs'] as num?, macrosOf(entry)['fat'] as num?)}',
                ),
                trailing: IconButton(
                  tooltip: 'Togli dal diario',
                  onPressed: () => state.removeMeal(entry['id'] as int),
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  void shiftDay(dynamic state, int delta) {
    final current = DateTime.tryParse(state.day) ?? DateTime.now();
    state.setDay(dayKey(current.add(Duration(days: delta))));
  }
}

/// Riga con i micro-nutrienti del giorno, se ci sono.
class _MicrosCard extends StatelessWidget {
  const _MicrosCard({required this.micros});

  final Map<String, dynamic> micros;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Micro-nutrienti di oggi', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                for (final entry in microLabels.entries)
                  if (micros[entry.key] is num)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(entry.value, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
                        Text(
                          '${amountText(micros[entry.key] as num)} mg',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: Theme.of(context).textTheme.titleMedium),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
