import 'package:flutter/material.dart';

import '../format.dart';
import '../main.dart';
import 'add_food_page.dart';
import 'edit_food_page.dart';

enum _PantryFilter { all, inStock, archive }
enum _PantrySort { name, expiry, stock, protein, carbs, fat, kcal }

class PantryPage extends StatefulWidget {
  const PantryPage({super.key});

  @override
  State<PantryPage> createState() => _PantryPageState();
}

class _PantryPageState extends State<PantryPage> {
  final search = TextEditingController();
  _PantryFilter filter = _PantryFilter.all;
  _PantrySort sort = _PantrySort.name;
  bool lowStockOnly = false;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _filteredFoods(dynamic state) {
    final query = search.text.trim().toLowerCase();
    var foods = state.foods
        .whereType<Map<String, dynamic>>()
        .where((food) => query.isEmpty || '${food['name']} ${food['brand'] ?? ''}'.toLowerCase().contains(query))
        .toList();

    // Filter by stock
    if (filter == _PantryFilter.inStock) {
      foods = foods.where((f) => ((f['stock_g'] as num?) ?? 0) > 0).toList();
    } else if (filter == _PantryFilter.archive) {
      foods = foods.where((f) => ((f['stock_g'] as num?) ?? 0) <= 0).toList();
    }

    // Low stock filter
    if (lowStockOnly) {
      foods = foods.where((f) {
        final stock = (f['stock_g'] as num?) ?? 0;
        final minStock = (f['min_stock'] as num?) ?? 0;
        return minStock > 0 && stock <= minStock;
      }).toList();
    }

    // Sort
    foods.sort((a, b) {
      switch (sort) {
        case _PantrySort.name:
          return '${a['name']}'.compareTo('${b['name']}');
        case _PantrySort.expiry:
          final ea = a['nearest_expiry']?.toString() ?? '9999-12-31';
          final eb = b['nearest_expiry']?.toString() ?? '9999-12-31';
          return ea.compareTo(eb);
        case _PantrySort.stock:
          final sa = (a['stock_g'] as num?) ?? 0;
          final sb = (b['stock_g'] as num?) ?? 0;
          return sa.compareTo(sb);
        case _PantrySort.protein:
          return ((b['protein'] as num?) ?? 0).compareTo((a['protein'] as num?) ?? 0);
        case _PantrySort.carbs:
          return ((b['carbs'] as num?) ?? 0).compareTo((a['carbs'] as num?) ?? 0);
        case _PantrySort.fat:
          return ((b['fat'] as num?) ?? 0).compareTo((a['fat'] as num?) ?? 0);
        case _PantrySort.kcal:
          return ((b['kcal'] as num?) ?? 0).compareTo((a['kcal'] as num?) ?? 0);
      }
    });

    return foods;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final foods = _filteredFoods(state);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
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
        // Filter chips + sort
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in _PantryFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(_filterLabel(f)),
                      selected: filter == f,
                      onSelected: (_) => setState(() => filter = f),
                    ),
                  ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Scorta bassa'),
                  selected: lowStockOnly,
                  onSelected: (v) => setState(() => lowStockOnly = v),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<_PantrySort>(
                  icon: const Icon(Icons.sort),
                  tooltip: 'Ordina',
                  onSelected: (v) => setState(() => sort = v),
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: _PantrySort.name, child: Text('Per nome')),
                    const PopupMenuItem(value: _PantrySort.expiry, child: Text('Per scadenza')),
                    const PopupMenuItem(value: _PantrySort.stock, child: Text('Per scorta')),
                    const PopupMenuItem(value: _PantrySort.protein, child: Text('Per proteine')),
                    const PopupMenuItem(value: _PantrySort.carbs, child: Text('Per carboidrati')),
                    const PopupMenuItem(value: _PantrySort.fat, child: Text('Per grassi')),
                    const PopupMenuItem(value: _PantrySort.kcal, child: Text('Per calorie')),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: foods.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      search.text.trim().isEmpty && filter == _PantryFilter.all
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
                    final kcal = food['kcal'];

                    // Expiry color
                    Color? expiryColor;
                    final nearestExpiry = food['nearest_expiry']?.toString();
                    if (nearestExpiry != null) {
                      final days = _daysUntil(nearestExpiry);
                      if (days <= 3) {
                        expiryColor = Theme.of(context).colorScheme.error;
                      } else if (days <= 7) {
                        expiryColor = Colors.orange;
                      }
                    }

                    return Dismissible(
                      key: ValueKey('food-${food['id']}'),
                      background: Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(left: 20),
                        color: Theme.of(context).colorScheme.primaryContainer,
                        child: const Icon(Icons.restaurant_outlined),
                      ),
                      secondaryBackground: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        child: const Icon(Icons.add_shopping_cart_outlined),
                      ),
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.startToEnd) {
                          await _swipeToDiary(context, state, food);
                        } else {
                          final ok = await state.addShoppingFood(food['id'] as int);
                          if (ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('${food['name']} aggiunto alla spesa.')),
                            );
                          }
                        }
                        return false;
                      },
                      child: Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        title: Text('${food['name']}'),
                        isThreeLine: true,
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              [
                                categoryName('${food['category']}'),
                                stock <= 0 ? 'In archivio' : gramsText(stock),
                                if (food['brand'] != null && '${food['brand']}'.isNotEmpty) '${food['brand']}',
                                if (nearestExpiry != null) 'scade ${dayLabel(nearestExpiry)}',
                              ].join(' · '),
                              style: expiryColor != null ? TextStyle(color: expiryColor) : null,
                            ),
                            if (kcal != null)
                              Text(
                                '${macrosLine(food['protein'] as num?, food['carbs'] as num?, food['fat'] as num?)} · ${kcal} kcal/100g',
                                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                              ),
                          ],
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
                    ),
                  );
                  },
                ),
        ),
      ],
    );
  }

  String _filterLabel(_PantryFilter f) {
    switch (f) {
      case _PantryFilter.all:
        return 'Tutti';
      case _PantryFilter.inStock:
        return 'In dispensa';
      case _PantryFilter.archive:
        return 'In archivio';
    }
  }

  int _daysUntil(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return date.difference(DateTime.now()).inDays;
    } catch (_) {
      return 999;
    }
  }

  Future<void> _swipeToDiary(BuildContext context, dynamic state, Map<String, dynamic> food) async {
    final gramsCtrl = TextEditingController(text: '100');
    final amount = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${food['name']}'),
        content: TextField(
          controller: gramsCtrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Grammi'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Annulla')),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(
              double.tryParse(gramsCtrl.text.replaceAll(',', '.')) ?? 0,
            ),
            child: const Text('Aggiungi'),
          ),
        ],
      ),
    );
    gramsCtrl.dispose();
    if (amount == null || amount <= 0 || !context.mounted) return;
    final meal = await _pickMeal(context);
    if (meal == null || !context.mounted) return;
    await state.addMeal(meal: meal, foodId: food['id'] as int, grams: amount);
  }

  Future<void> _openFood(BuildContext context, dynamic state, Map<String, dynamic> food) async {
    final grams = TextEditingController(text: amountText((food['stock_g'] as num?) ?? 0));
    final selectedTags = '${food['tags'] ?? ''}'.split(',').where((tag) => tag.isNotEmpty).toSet();
    final originalTags = Set<String>.from(selectedTags);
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
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                avatar: const Icon(Icons.label_outline, size: 16),
                label: Text(categoryName('${food['category']}')),
              ),
            ),
            _Nutrition(food: food),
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
                // Save tags if changed
                if (selectedTags.toString() != originalTags.toString()) {
                  await state.setFoodTags(food['id'] as int, selectedTags.toList());
                }
                if (ok && sheetContext.mounted) Navigator.of(sheetContext).pop();
              },
              child: const Text('Salva la scorta'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final ok = await state.setStock(food['id'] as int, 0);
                if (ok && sheetContext.mounted) Navigator.of(sheetContext).pop();
              },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Segna come finito (scorta a 0)'),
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
              onPressed: () async {
                // Save tags if changed before navigating
                if (selectedTags.toString() != originalTags.toString()) {
                  await state.setFoodTags(food['id'] as int, selectedTags.toList());
                }
                if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                if (context.mounted) {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => EditFoodPage(foodId: food['id'] as int)),
                  );
                }
              },
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Modifica dati (nome, barcode, valori)'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final gramsVal = double.tryParse(grams.text.replaceAll(',', '.'));
                if (gramsVal == null || gramsVal <= 0) {
                  ScaffoldMessenger.of(sheetContext).showSnackBar(
                    const SnackBar(content: Text('Inserisci i grammi da consumare.')),
                  );
                  return;
                }
                // Save tags if changed
                if (selectedTags.toString() != originalTags.toString()) {
                  await state.setFoodTags(food['id'] as int, selectedTags.toList());
                }
                final meal = await _pickMeal(sheetContext);
                if (meal == null) return;
                final ok = await state.addMeal(meal: meal, foodId: food['id'] as int, grams: gramsVal);
                if (ok && sheetContext.mounted) Navigator.of(sheetContext).pop();
              },
              icon: const Icon(Icons.restaurant_outlined),
              label: const Text('Consuma (aggiungi al diario)'),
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
                // Save food data for undo
                final foodCopy = Map<String, dynamic>.from(food);
                final ok = await state.deleteFood(food['id'] as int);
                if (ok && sheetContext.mounted) {
                  Navigator.of(sheetContext).pop();
                  _showUndoSnackbar(context, state, foodCopy);
                }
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

  Future<String?> _pickMeal(BuildContext context) async {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Per quale pasto?'),
        children: [
          for (final meal in mealKeys)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(meal),
              child: Text(mealName(meal)),
            ),
        ],
      ),
    );
  }

  void _showUndoSnackbar(BuildContext context, dynamic state, Map<String, dynamic> food) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${food['name']} eliminato.'),
        action: SnackBarAction(
          label: 'Annulla',
          onPressed: () async {
            // Re-create the food
            await state.addFood({
              'name': food['name'],
              'barcode': food['barcode'] ?? '',
              'unit': food['unit'] ?? 'g',
              'gramsPerPiece': food['grams_per_piece']?.toString() ?? '',
              'kcal': food['kcal']?.toString() ?? '',
              'protein': food['protein']?.toString() ?? '',
              'carbs': food['carbs']?.toString() ?? '',
              'fat': food['fat']?.toString() ?? '',
              'salt': food['salt']?.toString() ?? '',
              'tags': (food['tags'] ?? '').toString().split(',').where((t) => t.isNotEmpty).toList(),
            });
          },
        ),
        duration: const Duration(seconds: 5),
      ),
    );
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
                  'grams': qty,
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

/// Tabella dei valori per 100 g, con i micro-nutrienti se ci sono.
class _Nutrition extends StatelessWidget {
  const _Nutrition({required this.food});

  final Map<String, dynamic> food;

  String _v(String key, [String unit = '']) {
    final value = food[key] as num?;
    if (value == null) return '—';
    return '${amountText(value)}$unit';
  }

  @override
  Widget build(BuildContext context) {
    final micros = (food['micros'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text('Valori per 100 g', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            _cell('kcal', _v('kcal')),
            _cell('Proteine', _v('protein', ' g')),
            _cell('Carboidrati', _v('carbs', ' g')),
            _cell('Zuccheri', _v('sugars', ' g')),
            _cell('Grassi', _v('fat', ' g')),
            _cell('Saturi', _v('saturated_fat', ' g')),
            _cell('Fibre', _v('fiber', ' g')),
            _cell('Sale', _v('salt', ' g')),
          ],
        ),
        if (micros.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Micro-nutrienti (per 100 g)', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              for (final entry in microLabels.entries)
                if (micros[entry.key] is num)
                  _cell(entry.value, '${amountText(micros[entry.key] as num)} mg'),
            ],
          ),
        ],
      ],
    );
  }

  Widget _cell(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    );
  }
}
