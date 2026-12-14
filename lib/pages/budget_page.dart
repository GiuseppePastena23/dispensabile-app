import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../format.dart';
import '../main.dart';
import '../receipt.dart';
import 'purchase_page.dart';

const _categoryNames = {
  'food': 'Alimentari',
  'home': 'Casa',
  'other': 'Altro',
};

String _categoryName(String? key) => _categoryNames[key ?? ''] ?? 'Altro';

IconData _categoryIcon(String? key) => switch (key) {
      'home' => Icons.cleaning_services_outlined,
      'other' => Icons.shopping_bag_outlined,
      _ => Icons.restaurant_outlined,
    };

class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  bool reading = false;

  static double _num(dynamic value) => (value as num?)?.toDouble() ?? 0;

  static List<Map<String, dynamic>> _maps(dynamic value) =>
      (value as List<dynamic>?)?.whereType<Map<String, dynamic>>().toList() ?? <Map<String, dynamic>>[];

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String _iso(DateTime date) => '${date.year}-${_two(date.month)}-${_two(date.day)}';

  static String _inputText(num value) {
    final fixed = value.toStringAsFixed(2);
    final short = fixed.endsWith('.00') ? fixed.substring(0, fixed.length - 3) : fixed;
    return short.replaceAll('.', ',');
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final budget = state.budget;
    final scheme = Theme.of(context).colorScheme;

    if (budget.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Budget spesa')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Budget non disponibile.', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(onPressed: state.refresh, child: const Text('Riprova')),
              ],
            ),
          ),
        ),
      );
    }

    final amount = _num(budget['budget']);
    final spent = _num(budget['spent']);
    final remaining = _num(budget['remaining']);
    final startSpent = _num(budget['startSpent']);
    final advice = (budget['advice'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final expenses = _maps(budget['expenses']);
    final byStore = _maps(budget['byStore']);
    final byCategory = _maps(budget['byCategory']);

    final color = remaining <= 0
        ? scheme.error
        : remaining < amount * 0.3
            ? Colors.orange
            : Colors.green;

    final storeRows = <(String, double, int)>[
      for (final row in byStore)
        ('${row['store'] ?? 'Senza negozio'}', _num(row['total']), (row['count'] as num?)?.toInt() ?? 0),
    ];

    final categoryRows = <(String, double, int)>[
      for (final row in byCategory)
        (_categoryName('${row['category']}'), _num(row['total']), (row['count'] as num?)?.toInt() ?? 0),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Budget spesa')),
      body: RefreshIndicator(
        onRefresh: state.refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (reading) const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: LinearProgressIndicator(),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('Budget mensile', style: Theme.of(context).textTheme.titleMedium)),
                        Text(euroText(amount), style: Theme.of(context).textTheme.titleMedium),
                        TextButton(onPressed: _editBudget, child: const Text('Cambia')),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Restano', style: TextStyle(color: scheme.onSurfaceVariant)),
                    Text(
                      euroText(remaining),
                      style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: color),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: amount > 0 ? (spent / amount).clamp(0, 1).toDouble() : 0,
                        minHeight: 10,
                        backgroundColor: scheme.surfaceContainerHighest,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Speso ${euroText(spent)} di ${euroText(amount)}',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Già speso prima: ${euroText(startSpent)}',
                            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                          ),
                        ),
                        TextButton(onPressed: _editStart, child: const Text('Cambia')),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            [
                              'Riparte il giorno ${(budget['startDay'] as num?)?.toInt() ?? 1}',
                              if (_periodText(budget).isNotEmpty) _periodText(budget),
                            ].join(' · '),
                            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                          ),
                        ),
                        TextButton(onPressed: _editStartDay, child: const Text('Cambia')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _adviceCard(advice, remaining, amount),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: reading ? null : _readReceipt,
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: Text(reading ? 'Leggo…' : 'Scontrino'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _expenseDialog(),
                    icon: const Icon(Icons.add),
                    label: const Text('Spesa'),
                  ),
                ),
              ],
            ),
            if (byStore.isNotEmpty) ...[
              const SizedBox(height: 16),
              _rowsCard('Dove spendi', storeRows),
            ],
            if (byCategory.isNotEmpty) ...[
              const SizedBox(height: 12),
              _rowsCard('Come spendi', categoryRows),
            ],
            const SizedBox(height: 16),
            _expensesCard(expenses),
          ],
        ),
      ),
    );
  }

  Widget _adviceCard(Map<String, dynamic> advice, double remaining, double amount) {
    if (advice.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final lines = <String>[];

    final daysLeft = (advice['daysLeft'] as num?)?.toInt() ?? 0;
    final dailyLeft = advice['dailyLeft'] as num?;
    final avg = advice['avgReceipt'] as num?;
    final count = (advice['receiptCount'] as num?)?.toInt() ?? 0;
    final forecast = advice['forecast'] as num?;

    if (remaining < 0) {
      lines.add('Hai superato il budget di ${euroText(-remaining)}.');
    } else if (daysLeft > 0 && dailyLeft != null) {
      lines.add(
        'Restano ${euroText(remaining)} per $daysLeft ${daysLeft == 1 ? 'giorno' : 'giorni'}: '
        '${euroText(dailyLeft)} al giorno.',
      );
    }

    if (count >= 3 && avg != null) {
      lines.add('Media scontrino ${euroText(avg)} ($count negli ultimi 60 giorni).');
    } else {
      lines.add('Aggiungi altri scontrini: i consigli diventano precisi.');
    }

    if (forecast != null && forecast > 0) {
      if (amount > 0 && forecast > amount) {
        lines.add('Con questo ritmo chiudi a ${euroText(forecast)}: ${euroText(forecast - amount)} sopra il budget.');
      } else {
        lines.add('Con questo ritmo chiudi a ${euroText(forecast)}.');
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.lightbulb_outline, size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                Text('Consiglio', style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 6),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(line),
              ),
          ],
        ),
      ),
    );
  }

  Widget _rowsCard(String title, List<(String, double, int)> rows) {
    final scheme = Theme.of(context).colorScheme;
    final total = rows.fold<double>(0, (sum, row) => sum + row.$2);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(row.$1)),
                    Text(euroText(row.$2), style: const TextStyle(fontWeight: FontWeight.bold)),
                    SizedBox(
                      width: 54,
                      child: Text(
                        total > 0 ? '${(row.$2 / total * 100).round()}%' : '',
                        textAlign: TextAlign.right,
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
  }

  String _itemsLine(List items) {
    final names = <String>[];
    for (final item in items) {
      if (item is Map) {
        final name = '${item['name'] ?? ''}'.trim();
        if (name.isEmpty) continue;
        final price = item['price'];
        names.add(price is num && price > 0 ? '$name ${euroText(price)}' : name);
      } else {
        names.add('$item');
      }
    }
    if (names.length <= 4) return names.join(', ');
    return '${names.take(4).join(', ')} e altri ${names.length - 4}';
  }

  Widget _expensesCard(List<Map<String, dynamic>> expenses) {
    final scheme = Theme.of(context).colorScheme;
    final today = AppScope.of(context).day;
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final expense in expenses) {
      groups.putIfAbsent('${expense['day']}', () => <Map<String, dynamic>>[]).add(expense);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('Spese', style: Theme.of(context).textTheme.titleMedium),
            ),
            if (expenses.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Nessuna spesa questo mese.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              )
            else
              for (final entry in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
                  child: Text(
                    entry.key == today ? 'Oggi' : dayLabel(entry.key),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: scheme.primary),
                  ),
                ),
                for (final expense in entry.value)
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    onTap: () => _openPurchase(expense),
                    leading: Icon(_categoryIcon('${expense['category']}'), size: 20),
                    title: Text('${expense['store'] ?? 'Spesa'}'),
                    subtitle: Text(
                      [
                        '${_categoryName('${expense['category']}')} · '
                            '${expense['source'] == 'receipt' ? 'Scontrino' : 'A mano'}',
                        if (expense['items'] is List && (expense['items'] as List).isNotEmpty)
                          _itemsLine(expense['items'] as List),
                      ].join('\n'),
                    ),
                    isThreeLine: expense['items'] is List && (expense['items'] as List).isNotEmpty,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          euroText(_num(expense['amount'])),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          tooltip: 'Modifica',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _expenseDialog(expense: expense),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                        ),
                        IconButton(
                          tooltip: 'Cancella',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _deleteExpense(expense),
                          icon: const Icon(Icons.delete_outline, size: 18),
                        ),
                      ],
                    ),
                  ),
              ],
          ],
        ),
      ),
    );
  }

  Future<void> _editBudget() async {
    final state = AppScope.of(context);
    final budget = state.budget;
    final amount = _num(budget['budget']);
    final start = _num(budget['startSpent']);
    final controller = TextEditingController(text: _inputText(amount));

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Budget mensile'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Euro al mese'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Salva')),
        ],
      ),
    );

    final value = double.tryParse(controller.text.replaceAll(',', '.'));
    controller.dispose();
    if (saved != true) return;
    if (value == null || value <= 0) {
      _snack('Scrivi un importo maggiore di zero.');
      return;
    }
    final ok = await state.setBudget(value, start);
    if (!ok) _snack(state.error ?? 'Budget non salvato.');
  }

  Future<void> _editStart() async {
    final state = AppScope.of(context);
    final budget = state.budget;
    final amount = _num(budget['budget']);
    final start = _num(budget['startSpent']);
    final controller = TextEditingController(text: _inputText(start));

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Già speso questo mese'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Euro già spesi',
            helperText: 'Se ti restano 150 su 200, scrivi 50.',
            helperMaxLines: 2,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Salva')),
        ],
      ),
    );

    final value = double.tryParse(controller.text.replaceAll(',', '.'));
    controller.dispose();
    if (saved != true) return;
    if (value == null || value < 0) {
      _snack('Scrivi quanto hai già speso.');
      return;
    }
    final ok = await state.setBudget(amount, value);
    if (!ok) _snack(state.error ?? 'Modifica non salvata.');
  }

  Future<void> _readReceipt() async {
    if (kIsWeb) {
      _snack('Lo scontrino si legge solo dal telefono. Scrivi la spesa a mano.');
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Fotocamera'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galleria'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final file = await ImagePicker().pickImage(source: source);
    if (file == null) return;

    setState(() => reading = true);
    try {
      final input = InputImage.fromFilePath(file.path);
      final recognizer = TextRecognizer();
      RecognizedText recognized;
      try {
        recognized = await recognizer.processImage(input);
      } finally {
        await recognizer.close();
      }
      if (!mounted) return;
      final rows = _receiptRows(recognized);
      setState(() => reading = false);
      final parsed = rows.isEmpty ? parseReceipt(recognized.text) : parseReceiptRows(rows);
      final state = AppScope.of(context);
      final lines = rows.isEmpty ? recognized.text.split('\n') : mergeReceiptRows(rows).split('\n');
      final store = matchStore(lines, state.stores);

      // I nomi dei prodotti stanno nella colonna di sinistra: la leggo da sola,
      // così prezzi e IVA non sporcano l'elenco.
      String? namesText;
      try {
        final namesImage = await _leftSide(file.path);
        final namesRecognizer = TextRecognizer();
        try {
          namesText = (await namesRecognizer.processImage(namesImage)).text;
        } finally {
          await namesRecognizer.close();
        }
      } catch (_) {
        namesText = null;
      }
      // Nome e prezzo stanno sulla stessa riga: vale la posizione. I nomi del
      // ritaglio di sinistra sono più puliti: uso quelli, con gli stessi prezzi.
      final priced = rows.isEmpty ? parseReceiptProducts(lines) : parseReceiptProductsFromRows(rows);
      final names = namesText == null ? const <String>[] : parseReceiptItems(namesText.split('\n'));
      // Se nome e prezzo non stanno sulla stessa riga, tengo almeno i nomi.
      final reads = priced.isEmpty ? [for (final name in names) ReceiptItem(name)] : priced;
      final cleaned = dropStoreLines(renameItems(reads, names), store ?? parsed.store);
      // Lo stesso prodotto letto due volte diventa una riga sola.
      final products = fillKnownPrices(mergeSimilarProducts(cleaned), state.productPrices);
      if (parsed.total == null) _snack('Non ho trovato il totale. Scrivilo tu.');
      final chosen = await _expenseDialog(receipt: parsed, storeName: store, products: products);

      // Dopo lo scontrino mostro il riepilogo: da lì porti i prodotti in dispensa.
      if (chosen != null && chosen.isNotEmpty && mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PurchasePage(
              store: store ?? parsed.store,
              total: parsed.total,
              items: chosen,
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => reading = false);
      _snack('Non riesco a leggere lo scontrino.');
    }
  }

  String _periodText(Map<String, dynamic> budget) {
    final start = DateTime.tryParse('${budget['periodStart'] ?? ''}');
    final end = DateTime.tryParse('${budget['periodEnd'] ?? ''}');
    if (start == null || end == null) return '';
    return '${dayLabel(_iso(start))} → ${dayLabel(_iso(end))}';
  }

  /// Il budget di solito riparte il primo del mese, ma puoi scegliere un altro giorno.
  Future<void> _editStartDay() async {
    final state = AppScope.of(context);
    var day = (state.budget['startDay'] as num?)?.toInt() ?? 1;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Quando riparte il budget?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Giorno $day del mese'),
              Slider(
                value: day.toDouble(),
                min: 1,
                max: 28,
                divisions: 27,
                label: '$day',
                onChanged: (value) => setDialogState(() => day = value.round()),
              ),
              Text(
                'Il budget va dal giorno $day al giorno ${day == 1 ? 28 : day - 1} del mese dopo. '
                'Non vado oltre il 28: il 29, 30 e 31 non ci sono in tutti i mesi.',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Annulla')),
            FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Salva')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final done = await state.setBudgetStartDay(day);
    if (!done) _snack(state.error ?? 'Giorno non salvato.');
  }

  /// Finestra della spesa. Se salvo, torna l'elenco dei prodotti scelti:
  /// serve al riepilogo dell'acquisto.
  Future<List<Map<String, dynamic>>?> _expenseDialog({
    Map<String, dynamic>? expense,
    ReceiptText? receipt,
    String? storeName,
    List<ReceiptItem>? products,
  }) async {
    final state = AppScope.of(context);
    final amountController = TextEditingController(
      text: expense != null
          ? _inputText(_num(expense['amount']))
          : receipt?.total != null
              ? _inputText(receipt!.total!)
              : '',
    );
    final storeController = TextEditingController(
      text: '${expense?['store'] ?? storeName ?? receipt?.store ?? ''}',
    );
    // Prodotti della spesa: ognuno si può togliere o correggere prima di salvare.
    final items = <Map<String, dynamic>>[];
    if (products != null) {
      for (final product in products) {
        items.add({
          'name': product.name,
          'price': product.price,
          'chosen': true,
          'copies': product.copies,
        });
      }
    } else {
      for (final raw in (expense?['items'] as List<dynamic>? ?? const [])) {
        if (raw is Map) {
          items.add({'name': '${raw['name'] ?? ''}', 'price': raw['price'], 'chosen': true, 'copies': 1});
        } else if ('$raw'.trim().isNotEmpty) {
          items.add({'name': '$raw', 'price': null, 'chosen': true, 'copies': 1});
        }
      }
    }

    var category = '${expense?['category'] ?? 'food'}';
    var day = DateTime.tryParse('${expense?['day'] ?? state.day}') ?? DateTime.now();
    String? error;
    var saving = false;

    final now = DateTime.now();
    final first = DateTime(now.year, now.month, 1);
    final last = DateTime(now.year, now.month + 1, 0);

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(expense == null ? 'Nuova spesa' : 'Modifica spesa'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: amountController,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Totale (€)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: storeController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Negozio', hintText: 'Facoltativo'),
                ),
                const SizedBox(height: 8),
                _productsBlock(items, setDialogState),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final item in const {'food': 'Alimentari', 'home': 'Casa', 'other': 'Altro'}.entries)
                      ChoiceChip(
                        label: Text(item.value),
                        selected: category == item.key,
                        onSelected: (_) => setDialogState(() => category = item.key),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          final picked = await showDatePicker(
                            context: dialogContext,
                            initialDate: day,
                            firstDate: first,
                            lastDate: last,
                          );
                          if (picked != null) setDialogState(() => day = picked);
                        },
                  icon: const Icon(Icons.event_outlined),
                  label: Text(dayLabel(_iso(day))),
                ),
                if (error != null)
                  Text(error!, style: TextStyle(color: Theme.of(dialogContext).colorScheme.error)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final value = double.tryParse(amountController.text.replaceAll(',', '.'));
                      if (value == null || value <= 0) {
                        setDialogState(() => error = 'Scrivi un importo maggiore di zero.');
                        return;
                      }

                      final store = storeController.text.trim();
                      final dayIso = _iso(day);
                      setDialogState(() {
                        saving = true;
                        error = null;
                      });

                      if (expense == null && _isDuplicate(value, store, dayIso)) {
                        final go = await showDialog<bool>(
                          context: context,
                          builder: (confirmContext) => AlertDialog(
                            title: const Text("C'è già questa spesa"),
                            content: Text("Oggi c'è già una spesa di ${euroText(value)}. La salvo lo stesso?"),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(confirmContext).pop(false),
                                child: const Text('No'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.of(confirmContext).pop(true),
                                child: const Text('Salva lo stesso'),
                              ),
                            ],
                          ),
                        );
                        if (go != true) {
                          setDialogState(() => saving = false);
                          return;
                        }
                      }

                      final payload = <String, dynamic>{
                        'amount': value,
                        'store': store,
                        'category': category,
                        'day': dayIso,
                        'items': [
                          for (final item in items)
                            if (item['chosen'] == true && '${item['name'] ?? ''}'.trim().isNotEmpty)
                              {
                                'name': '${item['name']}'.trim(),
                                'price': item['price'] is num ? item['price'] : null,
                              },
                        ],
                      };

                      final ok = expense == null
                          ? await state.addExpense(payload)
                          : await state.updateExpense(expense['id'] as int, payload);
                      if (!dialogContext.mounted) return;
                      if (ok) {
                        Navigator.of(dialogContext).pop(true);
                      } else {
                        setDialogState(() {
                          saving = false;
                          error = state.error ?? 'Non sono riuscito a salvare.';
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Salva'),
            ),
          ],
        ),
      ),
    );

    amountController.dispose();
    storeController.dispose();
    if (result != true) return null;
    if (mounted) _snack('Spesa salvata.');

    return [
      for (final item in items)
        if (item['chosen'] == true && '${item['name'] ?? ''}'.trim().isNotEmpty)
          {
            'name': '${item['name']}'.trim(),
            'price': item['price'] is num ? item['price'] : null,
          },
    ];
  }

  /// Elenco dei prodotti da controllare: spunta, prezzo e matita per correggere.
  Widget _productsBlock(List<Map<String, dynamic>> items, StateSetter setDialogState) {
    final scheme = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);

    var sum = 0.0;
    for (final item in items) {
      final price = item['price'];
      if (item['chosen'] == true && price is num) sum += price.toDouble();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Comprato (${items.length})', style: small),
            const Spacer(),
            IconButton(
              tooltip: 'Aggiungi prodotto',
              visualDensity: VisualDensity.compact,
              onPressed: () => _editProduct(items, null, setDialogState),
              icon: const Icon(Icons.add, size: 20),
            ),
          ],
        ),
        if (items.isEmpty)
          Text('Nessun prodotto letto. Puoi aggiungerlo con +.', style: small)
        else
          Text('Togli la spunta a quello che non hai comprato.', style: small),
        for (final item in items)
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            visualDensity: VisualDensity.compact,
            value: item['chosen'] == true,
            onChanged: (value) => setDialogState(() => item['chosen'] = value == true),
            title: Text(
              (item['copies'] as int? ?? 1) > 1
                  ? '${item['name']} ×${item['copies']}'
                  : '${item['name']}',
            ),
            subtitle: item['price'] is num ? Text(euroText(item['price'] as num), style: small) : null,
            secondary: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if ((item['copies'] as int? ?? 1) > 1)
                  IconButton(
                    tooltip: 'Dividi: non è lo stesso prodotto',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _splitProduct(items, item, setDialogState),
                    icon: const Icon(Icons.call_split, size: 18),
                  ),
                IconButton(
                  tooltip: 'Correggi',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _editProduct(items, item, setDialogState),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                ),
              ],
            ),
          ),
        if (sum > 0) Text('Somma dei prezzi scelti: ${euroText(sum)}', style: small),
      ],
    );
  }

  /// Riapro il riepilogo di un acquisto già salvato: da qui porto i prodotti
  /// in dispensa anche giorni dopo.
  void _openPurchase(Map<String, dynamic> expense) {
    final items = <Map<String, dynamic>>[];
    for (final raw in (expense['items'] as List<dynamic>? ?? const [])) {
      if (raw is Map) {
        items.add({'name': '${raw['name'] ?? ''}', 'price': raw['price']});
      } else if ('$raw'.trim().isNotEmpty) {
        items.add({'name': '$raw', 'price': null});
      }
    }
    if (items.isEmpty) {
      _snack('Questa spesa non ha prodotti salvati.');
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PurchasePage(
          store: expense['store'] == null ? null : '${expense['store']}',
          total: _num(expense['amount']),
          items: items,
        ),
      ),
    );
  }

  /// Stacco una copia dal prodotto unito: torna una riga a sé, con il suo
  /// prezzo. Serve quando l'unione era sbagliata.
  void _splitProduct(
    List<Map<String, dynamic>> items,
    Map<String, dynamic> item,
    StateSetter setDialogState,
  ) {
    final copies = (item['copies'] as int?) ?? 1;
    if (copies < 2) return;

    final price = item['price'];
    double? each;
    double? rest;
    if (price is num) {
      each = (price / copies * 100).round() / 100;
      rest = ((price - each) * 100).round() / 100;
    }

    setDialogState(() {
      item['copies'] = copies - 1;
      item['price'] = rest;
      items.add({
        'name': '${item['name']}',
        'price': each,
        'chosen': item['chosen'],
        'copies': 1,
      });
    });
  }

  Future<void> _editProduct(
    List<Map<String, dynamic>> items,
    Map<String, dynamic>? item,
    StateSetter setDialogState,
  ) async {
    final nameController = TextEditingController(text: '${item?['name'] ?? ''}');
    final price = item?['price'];
    final priceController = TextEditingController(
      text: price is num ? _inputText(price.toDouble()) : '',
    );

    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item == null ? 'Aggiungi prodotto' : 'Correggi prodotto'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nome'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: priceController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Prezzo (€)', hintText: 'Facoltativo'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(<String, dynamic>{
              'name': nameController.text.trim(),
              'price': double.tryParse(priceController.text.replaceAll(',', '.')),
            }),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    nameController.dispose();
    priceController.dispose();
    if (saved == null) return;

    final name = '${saved['name'] ?? ''}'.trim();
    if (name.isEmpty) return;
    setDialogState(() {
      if (item == null) {
        items.add({'name': name, 'price': saved['price'], 'chosen': true, 'copies': 1});
      } else {
        item['name'] = name;
        item['price'] = saved['price'];
        item['copies'] = 1;
      }
    });
  }

  /// Taglio la parte sinistra della foto: lì ci sono i nomi dei prodotti.
  Future<InputImage> _leftSide(String path) async {
    final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final width = (image.width * 0.62).round();

    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImage(image, Offset.zero, Paint());
    final cropped = await recorder.endRecording().toImage(width, image.height);
    final data = await cropped.toByteData(format: ui.ImageByteFormat.png);

    final out = File('${Directory.systemTemp.path}/scontrino_nomi.png');
    await out.writeAsBytes(data!.buffer.asUint8List());
    return InputImage.fromFilePath(out.path);
  }

  /// Una riga per ogni parola letta: le colonne si uniscono per altezza.
  /// Uso le parole, non le righe: ML Kit a volte unisce più righe in una.
  List<TextRow> _receiptRows(RecognizedText recognized) {
    final rows = <TextRow>[];
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        if (line.elements.isEmpty) {
          rows.add((
            top: line.boundingBox.top,
            bottom: line.boundingBox.bottom,
            left: line.boundingBox.left,
            right: line.boundingBox.right,
            text: line.text,
          ));
          continue;
        }
        for (final element in line.elements) {
          rows.add((
            top: element.boundingBox.top,
            bottom: element.boundingBox.bottom,
            left: element.boundingBox.left,
            right: element.boundingBox.right,
            text: element.text,
          ));
        }
      }
    }
    return rows;
  }

  bool _isDuplicate(num value, String store, String day) {
    final budget = AppScope.of(context).budget;
    final expenses = _maps(budget['expenses']);
    return expenses.any((expense) {
      final amount = _num(expense['amount']);
      return expense['day'] == day &&
          (amount - value).abs() < 0.005 &&
          '${expense['store'] ?? ''}'.toLowerCase() == store.toLowerCase();
    });
  }

  Future<void> _deleteExpense(Map<String, dynamic> expense) async {
    final state = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancellare la spesa?'),
        content: Text('${expense['store'] ?? 'Spesa'} · ${euroText(_num(expense['amount']))}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Cancella')),
        ],
      ),
    );
    if (ok != true) return;
    final done = await state.removeExpense(expense['id'] as int);
    if (!done) _snack(state.error ?? 'Spesa non cancellata.');
  }
}
