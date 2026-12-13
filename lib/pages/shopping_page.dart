import 'package:flutter/material.dart';

import '../format.dart';
import '../main.dart';

class ShoppingPage extends StatefulWidget {
  const ShoppingPage({super.key});

  @override
  State<ShoppingPage> createState() => _ShoppingPageState();
}

class _ShoppingPageState extends State<ShoppingPage> {
  final name = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final items = state.shoppingItems.whereType<Map<String, dynamic>>().toList();
    final scheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: name,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Cosa devi comprare?'),
                  onSubmitted: (_) => add(state),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Aggiungi alla lista',
                onPressed: () => add(state),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('La lista è vuota.\nLe scorte basse finiscono qui da sole.', textAlign: TextAlign.center),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final origin = '${item['origin']}';
                    final hint = switch (origin) {
                      'low' => 'Scorta bassa',
                      'expiry' => 'In scadenza',
                      'menu' => 'Dal menu',
                      'chosen' => 'Aggiunto da te',
                      _ => 'Nota',
                    };

                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        title: Text('${item['name']}'),
                        subtitle: Text(
                          [
                            hint,
                            if ((item['suggested_g'] as num?) != null && (item['suggested_g'] as num) > 0)
                              'consigliato ${gramsText(item['suggested_g'] as num)}',
                          ].join(' · '),
                          style: TextStyle(color: origin == 'low' ? scheme.error : scheme.onSurfaceVariant),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Comprato',
                              onPressed: () => buy(state, item),
                              icon: const Icon(Icons.check),
                            ),
                            IconButton(
                              tooltip: 'Togli dalla lista',
                              onPressed: () => state.removeShoppingItem(item['id'] as int),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> add(dynamic state) async {
    final value = name.text.trim();
    if (value.isEmpty) return;
    final ok = await state.addShoppingItem(value);
    if (ok) name.clear();
  }

  Future<void> buy(dynamic state, Map<String, dynamic> item) async {
    final controller = TextEditingController(
      // Per una voce scritta a mano non ci sono grammi suggeriti: campo vuoto.
      text: item['food_id'] == null ? '' : amountText((item['suggested_g'] as num?) ?? 0),
    );
    final grams = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Ho comprato ${item['name']}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Grammi comprati'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Annulla')),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(
              double.tryParse(controller.text.replaceAll(',', '.')) ?? 0,
            ),
            child: const Text('Aggiungi in dispensa'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (grams == null || grams <= 0) return;
    await state.buyShoppingItem(item['id'] as int, grams);
  }
}
