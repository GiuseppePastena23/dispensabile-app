import 'package:flutter/material.dart';

import '../format.dart';
import '../main.dart';

String _dayKey(DateTime date) => '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

class WeeklyMenuPage extends StatefulWidget {
  const WeeklyMenuPage({super.key});

  @override
  State<WeeklyMenuPage> createState() => _WeeklyMenuPageState();
}

class _WeeklyMenuPageState extends State<WeeklyMenuPage> {
  final List<Map<String, dynamic>> _days = <Map<String, dynamic>>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = AppScope.of(context);
    final now = DateTime.now();
    final results = <Map<String, dynamic>>[];
    for (int i = 0; i < 7; i++) {
      final date = now.add(Duration(days: i));
      final key = _dayKey(date);
      try {
        final data = await state.api.menu(key);
        results.add({'date': date, 'key': key, 'data': data});
      } catch (_) {
        results.add({'date': date, 'key': key, 'data': null});
      }
    }
    if (mounted) {
      setState(() {
        _days.clear();
        _days.addAll(results);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Menu della settimana')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: _days.length,
              itemBuilder: (context, index) {
                final entry = _days[index];
                final date = entry['date'] as DateTime;
                final data = entry['data'] as Map<String, dynamic>?;
                final meals = (data?['meals'] as List<dynamic>?) ?? <dynamic>[];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${dayLabel(_dayKey(date))} ${date.day}/${date.month}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (meals.isEmpty)
                          Text('Nessun dato', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13))
                        else
                          for (final meal in meals.whereType<Map<String, dynamic>>())
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  SizedBox(width: 90, child: Text(mealName('${meal['meal']}'), style: const TextStyle(fontSize: 13))),
                                  Expanded(
                                    child: Text(
                                      meal['plan'] == null
                                          ? 'da generare'
                                          : '~${amountText((meal['plan']['kcal'] as num?) ?? 0)} kcal · '
                                            '${(meal['plan']['protein'] as num?)?.toStringAsFixed(0) ?? '?'}g prot · '
                                            '${(meal['plan']['carbs'] as num?)?.toStringAsFixed(0) ?? '?'}g carb',
                                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                                    ),
                                  ),
                                ],
                              ),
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
