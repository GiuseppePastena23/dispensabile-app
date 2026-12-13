import 'package:flutter/material.dart';

import '../format.dart';
import '../main.dart';
import 'add_food_page.dart';
import 'edit_food_page.dart';

class PantryPage extends StatefulWidget {
  const PantryPage({super.key});

  @override
  State<PantryPage> createState() => _PantryPageState();
}

class _PantryPageState extends State<PantryPage> {
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final query = search.text.trim().toLowerCase();
    final foods = state.foods
        .whereType<Map<String, dynamic>>()
        .where((food) => query.isEmpty || '${food['name']} ${food['brand'] ?? ''}'.toLowerCase().contains(query))
        .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: search,
                  decoration: const InputDecoration(
                    hintText: 'Cerca in dispensa',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Aggiungi prodotto',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AddFoodPage()),
                ),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: foods.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      query.isEmpty
                          ? 'La dispensa è vuota. Aggiungi il primo prodotto.'
                          : 'Nessun alimento trovato.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: foods.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final food = foods[index];
                    final stock = (food['stock_g'] as num?) ?? 0;
                    final minStock = (food['min_stock'] as num?) ?? 0;
                    final low = minStock > 0 && stock <= minStock;

                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        title: Text('${food['name']}'),
                        subtitle: Text(
                          [
                            stock <= 0 ? 'In archivio' : gramsText(stock),
                            if (food['brand'] != null && '${food['brand']}'.isNotEmpty) '${food['brand']}',
                            if (food['nearest_expiry'] != null) 'scade ${dayLabel('${food['nearest_expiry']}')}',
                          ].join(' · '),
                        ),
                        leading: CircleAvatar(
                          backgroundColor: low
                              ? Theme.of(context).colorScheme.errorContainer
                              : Theme.of(context).colorScheme.primaryContainer,
                          child: Icon(
                            low ? Icons.warning_amber_outlined : Icons.local_dining_outlined,
                            size: 20,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openFood(context, state, food),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _openFood(BuildContext context, dynamic state, Map<String, dynamic> food) async {
    final grams = TextEditingController(text: amountText((food['stock_g'] as num?) ?? 0));
    final selectedTags = '${food['tags'] ?? ''}'.split(',').where((tag) => tag.isNotEmpty).toSet();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${food['name']}', style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('In dispensa: ${gramsText((food['stock_g'] as num?) ?? 0)}'),
            const SizedBox(height: 16),
            TextField(
              controller: grams,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Quanto ne resta (g)'),
            ),
            const SizedBox(height: 14),
            Text('Va bene per', style: Theme.of(sheetContext).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final tag in mealKeys)
                  FilterChip(
                    label: Text(mealName(tag)),
                    selected: selectedTags.contains(tag),
                    onSelected: (on) {
                      setSheetState(() {
                        if (on) {
                          selectedTags.add(tag);
                        } else {
                          selectedTags.remove(tag);
                        }
                      });
                      state.setFoodTags(food['id'] as int, selectedTags.toList());
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                final value = double.tryParse(grams.text.replaceAll(',', '.'));
                if (value == null || value < 0) return;
                final ok = await state.setStock(food['id'] as int, value);
                if (ok && sheetContext.mounted) Navigator.of(sheetContext).pop();
              },
              child: const Text('Salva la scorta'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.of(sheetContext).pop();
                await _buyMore(context, state, food);
              },
              icon: const Icon(Icons.add_shopping_cart_outlined),
              label: const Text('Ho comprato di nuovo (aggiungi scorta)'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => EditFoodPage(foodId: food['id'] as int)),
                );
              },
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Modifica dati (nome, barcode, valori)'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: sheetContext,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Eliminare l\'alimento?'),
                    content: Text('Tolgo "${food['name']}" dalla dispensa.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Annulla')),
                      FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Elimina')),
                    ],
                  ),
                );
                if (confirmed != true) return;
                final ok = await state.deleteFood(food['id'] as int);
                if (ok && sheetContext.mounted) Navigator.of(sheetContext).pop();
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Elimina alimento'),
            ),
                    ],
        ),
      ),
      ),
      ),
    );
    grams.dispose();
  }

  Future<void> _buyMore(BuildContext context, dynamic state, Map<String, dynamic> food) async {
    final gramsCtrl = TextEditingController();
    final pieceCtrl = TextEditingController();
    bool opened = false;
    DateTime? expiry;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Ho comprato ${food['name']}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Prodotto già aperto'),
                  value: opened,
                  onChanged: (v) => setDialogState(() => opened = v),
                ),
                TextField(
                  controller: gramsCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: opened ? 'Quanto ne resta' : 'Grammi comprati',
                  ),
                ),
                if (opened) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: pieceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Quantità originale'),
                  ),
                ],
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_outlined),
                  title: Text(expiry == null ? 'Scadenza (facoltativa)' : 'Scade il ${expiry!.day}/${expiry!.month}/${expiry!.year}'),
                  trailing: expiry == null ? null : IconButton(
                    onPressed: () => setDialogState(() => expiry = null),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                  onTap: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: dialogContext,
                      initialDate: expiry ?? now,
                      firstDate: now.subtract(const Duration(days: 1)),
                      lastDate: now.add(const Duration(days: 3650)),
                    );
                    if (picked != null) setDialogState(() => expiry = picked);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Annulla')),
            FilledButton(
              onPressed: () async {
                final qty = double.tryParse(gramsCtrl.text.replaceAll(',', '.'));
                if (qty == null || qty <= 0) return;
                final payload = <String, dynamic>{
                  'grams': opened ? qty : qty,
                  'initialGrams': opened ? (double.tryParse(pieceCtrl.text.replaceAll(',', '.')) ?? qty) : null,
                  'expiresOn': expiry?.toIso8601String().substring(0, 10),
                };
                final ok = await state.addStock(food['id'] as int, payload);
                if (ok && dialogContext.mounted) Navigator.of(dialogContext).pop();
              },
              child: const Text('Aggiungi'),
            ),
          ],
        ),
      ),
    );
    gramsCtrl.dispose();
    pieceCtrl.dispose();
  }
}
