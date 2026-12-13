import 'package:flutter/material.dart';

import '../format.dart';
import '../main.dart';

class WaterPage extends StatelessWidget {
  const WaterPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final water = state.water;
    final total = (water['total_ml'] as num?) ?? 0;
    final goal = (water['goal_ml'] as num?) ?? 2000;
    final glass = (water['glass_ml'] as num?) ?? 250;
    final bottle = (water['bottle_ml'] as num?) ?? 500;
    final custom = (water['custom_ml'] as List<dynamic>?)?.whereType<num>().toList() ?? <num>[];
    final logs = (water['logs'] as List<dynamic>?) ?? <dynamic>[];
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Acqua'),
        actions: [
          IconButton(
            tooltip: 'Modifica le quantità',
            onPressed: () => editSettings(context, state, goal, glass, bottle, custom),
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Center(
            child: SizedBox(
              width: 180,
              height: 180,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 180,
                    height: 180,
                    child: CircularProgressIndicator(
                      value: ratio(total, goal),
                      strokeWidth: 14,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(mlText(total), style: Theme.of(context).textTheme.headlineSmall),
                      Text('di ${mlText(goal)}', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () => state.addWater(glass),
                  child: Text('+ ${mlText(glass)}'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () => state.addWater(bottle),
                  child: Text('+ ${mlText(bottle)}'),
                ),
              ),
            ],
          ),
          if (custom.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ml in custom)
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 18),
                    label: Text(mlText(ml)),
                    onPressed: () => state.addWater(ml),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          _CustomAmount(onAdd: state.addWater),
          const SizedBox(height: 20),
          Text('Bevute di oggi', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (logs.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Ancora niente. Aggiungi la prima bevuta.'),
            )
          else
            Card(
              child: Column(
                children: [
                  for (final log in logs.whereType<Map<String, dynamic>>())
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.local_drink_outlined),
                      title: Text(mlText(log['ml'] as num?)),
                      subtitle: Text(timeText('${log['created_at']}')),
                      trailing: IconButton(
                        onPressed: () => state.removeWater(log['id'] as int),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          Text('Storico (ultimi 7 giorni)', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _WaterHistory(state: state),
        ],
      ),
    );
  }

  String timeText(String value) {
    if (value.length >= 16) {
      final time = value.substring(11, 16);
      if (time.contains(':')) return time;
    }
    return value;
  }

  Future<void> editSettings(
    BuildContext context,
    dynamic state,
    num goal,
    num glass,
    num bottle,
    List<num> custom,
  ) async {
    final goalField = TextEditingController(text: amountText(goal));
    final glassField = TextEditingController(text: amountText(glass));
    final bottleField = TextEditingController(text: amountText(bottle));
    final customField = TextEditingController(
      text: custom.map((value) => amountText(value)).join(', '),
    );

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quantità dell\'acqua'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: goalField, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Obiettivo (ml)')),
            const SizedBox(height: 8),
            TextField(controller: glassField, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bicchiere (ml)')),
            const SizedBox(height: 8),
            TextField(controller: bottleField, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bottiglia (ml)')),
            const SizedBox(height: 8),
            TextField(
              controller: customField,
              decoration: const InputDecoration(
                labelText: 'Altre quantità (ml)',
                hintText: '330, 750',
                helperText: 'Diventano pulsanti in più. Separate da virgola.',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Annulla')),
          FilledButton(
            onPressed: () {
              final goalValue = double.tryParse(goalField.text.replaceAll(',', '.'));
              final glassValue = double.tryParse(glassField.text.replaceAll(',', '.'));
              final bottleValue = double.tryParse(bottleField.text.replaceAll(',', '.'));
              if (goalValue == null || glassValue == null || bottleValue == null) return;
              final customValues = <num>[];
              for (final part in customField.text.split(RegExp(r'[,;]'))) {
                final value = double.tryParse(part.trim().replaceAll(',', '.'));
                if (value != null && value > 0) customValues.add(value);
              }
              state.saveWaterSettings(goalValue, glassValue, bottleValue, customValues);
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Salva'),
          ),
        ],
      ),
    );
    goalField.dispose();
    glassField.dispose();
    bottleField.dispose();
    customField.dispose();
  }
}

class _CustomAmount extends StatefulWidget {
  const _CustomAmount({required this.onAdd});

  final Future<void> Function(num) onAdd;

  @override
  State<_CustomAmount> createState() => _CustomAmountState();
}

class _CustomAmountState extends State<_CustomAmount> {
  final amount = TextEditingController();

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(hintText: 'Altra quantità (ml)'),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: () {
            final value = double.tryParse(amount.text.replaceAll(',', '.'));
            if (value == null || value <= 0) return;
            widget.onAdd(value);
            amount.clear();
          },
          child: const Text('Aggiungi'),
        ),
      ],
    );
  }
}


class _WaterHistory extends StatefulWidget {
  const _WaterHistory({required this.state});
  final dynamic state;

  @override
  State<_WaterHistory> createState() => _WaterHistoryState();
}

class _WaterHistoryState extends State<_WaterHistory> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.state.waterHistory(7);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data ?? <Map<String, dynamic>>[];
        return Card(
          child: Column(
            children: [
              for (final row in data)
                ListTile(
                  dense: true,
                  title: Text('${row['day']}'),
                  trailing: Text('${mlText(row['total_ml'] as num?)} / ${mlText(row['goal_ml'] as num?)}'),
                ),
            ],
          ),
        );
      },
    );
  }
}
