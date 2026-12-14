import 'package:flutter/material.dart';

import '../format.dart';
import '../main.dart';
import 'budget_page.dart';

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

    final budgetAmount = (state.budget['budget'] as num?) ?? 0;
    final budgetLeft = (state.budget['remaining'] as num?) ?? 0;
    final budgetSpent = (state.budget['spent'] as num?) ?? 0;

    return Column(
      children: [
        if (budgetAmount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Card(
              child: ListTile(
                leading: const Icon(Icons.account_balance_wallet_outlined),
                title: Text('Budget: restano ${euroText(budgetLeft)}'),
                subtitle: Text('Speso ${euroText(budgetSpent)} di ${euroText(budgetAmount)}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BudgetPage()),
                ),
              ),
            ),
          ),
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
                onPressed: () => openPicker(state),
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
    if (value.isEmpty) {
      await addManual(state);
      return;
    }
    final ok = await state.addShoppingItem(value);
    if (ok) name.clear();
  }

  // Il più apre la scelta: dispensa, archivio o nome scritto a mano.
  Future<void> openPicker(dynamic state) async {
    final foods = state.foods.whereType<Map<String, dynamic>>().toList();
    final search = TextEditingController();

    final chosen = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final query = search.text.trim().toLowerCase();
          final found = foods
              .where((food) => query.isEmpty || '${food['name']}'.toLowerCase().contains(query))
              .toList();

          return SizedBox(
            height: 480,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: search,
                    decoration: const InputDecoration(
                      hintText: 'Cerca in dispensa o in archivio',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (_) => setSheetState(() {}),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Scrivi a mano'),
                  onTap: () => Navigator.of(sheetContext).pop('manual'),
                ),
                const Divider(height: 1),
                Expanded(
                  child: found.isEmpty
                      ? const Center(child: Text('Nessun alimento. Scrivi a mano.'))
                      : ListView.builder(
                          itemCount: found.length,
                          itemBuilder: (context, index) {
                            final food = found[index];
                            final stock = (food['stock_g'] as num?) ?? 0;
                            return ListTile(
                              title: Text('${food['name']}'),
                              subtitle: Text(stock > 0 ? 'In dispensa: ${gramsText(stock)}' : 'In archivio'),
                              trailing: stock > 0
                                  ? Icon(Icons.kitchen_outlined, size: 18, color: Theme.of(context).colorScheme.primary)
                                  : const Icon(Icons.inventory_2_outlined, size: 18),
                              onTap: () => Navigator.of(sheetContext).pop(food),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
    search.dispose();

    if (chosen is Map<String, dynamic>) {
      await state.addShoppingFood(chosen['id'] as int);
    } else if (chosen == 'manual') {
      await addManual(state);
    }
  }

  Future<void> addManual(dynamic state) async {
    final controller = TextEditingController(text: name.text.trim());
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nuova voce'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Cosa devi comprare'),
          onSubmitted: (text) => Navigator.of(dialogContext).pop(text),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Annulla')),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Aggiungi'),
          ),
        ],
      ),
    );
    controller.dispose();

    final text = value?.trim() ?? '';
    if (text.isEmpty) return;
    final ok = await state.addShoppingItem(text);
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
