import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../api.dart';
import '../format.dart';
import '../main.dart';

class EditFoodPage extends StatefulWidget {
  final int foodId;
  const EditFoodPage({super.key, required this.foodId});

  @override
  State<EditFoodPage> createState() => _EditFoodPageState();
}

class _EditFoodPageState extends State<EditFoodPage> {
  final name = TextEditingController();
  final barcode = TextEditingController();
  final pieceWeight = TextEditingController();
  final kcal = TextEditingController();
  final protein = TextEditingController();
  final carbs = TextEditingController();
  final fat = TextEditingController();
  final salt = TextEditingController();
  final sugars = TextEditingController();
  final saturatedFat = TextEditingController();
  final fiber = TextEditingController();
  final microCalcium = TextEditingController();
  final microIron = TextEditingController();
  final microMagnesium = TextEditingController();
  final microPotassium = TextEditingController();
  final microZinc = TextEditingController();
  final microVitaminC = TextEditingController();
  final searchName = TextEditingController();

  String unit = 'g';
  String category = '';
  bool loading = true;
  bool busy = false;
  bool advanced = false;
  String? info;
  String? error;
  final selectedTags = <String>{};
  List<Map<String, dynamic>> searchResults = <Map<String, dynamic>>[];
  bool searching = false;

  @override
  void initState() {
    super.initState();
    _loadFood();
  }

  Future<void> _loadFood() async {
    final state = AppScope.of(context);
    try {
      final food = state.foods.firstWhere(
        (f) => f is Map<String, dynamic> && f['id'] == widget.foodId,
        orElse: () => null,
      );
      if (food is Map<String, dynamic>) {
        name.text = '${food['name'] ?? ''}';
        barcode.text = '${food['barcode'] ?? ''}';
        unit = '${food['unit'] ?? 'g'}';
        if (food['gramsPerPiece'] != null) {
          pieceWeight.text = '${food['gramsPerPiece']}';
        }
        kcal.text = food['kcal'] != null ? '${food['kcal']}' : '';
        protein.text = food['protein'] != null ? '${food['protein']}' : '';
        carbs.text = food['carbs'] != null ? '${food['carbs']}' : '';
        fat.text = food['fat'] != null ? '${food['fat']}' : '';
        salt.text = food['salt'] != null ? '${food['salt']}' : '';
        sugars.text = food['sugars'] != null ? '${food['sugars']}' : '';
        saturatedFat.text = food['saturated_fat'] != null ? '${food['saturated_fat']}' : '';
        fiber.text = food['fiber'] != null ? '${food['fiber']}' : '';
        category = '${food['category'] ?? ''}';
        _applyMicros(food['micros']);
        final tags = food['tags'];
        if (tags is List) {
          selectedTags.addAll(tags.map((t) => '$t'));
        }
        advanced = kcal.text.isNotEmpty || protein.text.isNotEmpty;
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    for (final controller in [
      name, barcode, pieceWeight, kcal, protein, carbs, fat, salt, sugars, saturatedFat, fiber,
      microCalcium, microIron, microMagnesium, microPotassium, microZinc, microVitaminC, searchName,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  double? get piece => double.tryParse(pieceWeight.text.replaceAll(',', '.'));

  void _applyMicros(dynamic value) {
    final micros = value is Map<String, dynamic> ? value : <String, dynamic>{};
    void fill(TextEditingController controller, String key) {
      final found = micros[key];
      controller.text = found is num ? '$found' : '';
    }

    fill(microCalcium, 'calcium');
    fill(microIron, 'iron');
    fill(microMagnesium, 'magnesium');
    fill(microPotassium, 'potassium');
    fill(microZinc, 'zinc');
    fill(microVitaminC, 'vitamin-c');
  }

  Map<String, dynamic> _microsPayload() {
    final out = <String, dynamic>{};
    void add(TextEditingController controller, String key) {
      final value = double.tryParse(controller.text.replaceAll(',', '.'));
      if (value != null) out[key] = value;
    }

    add(microCalcium, 'calcium');
    add(microIron, 'iron');
    add(microMagnesium, 'magnesium');
    add(microPotassium, 'potassium');
    add(microZinc, 'zinc');
    add(microVitaminC, 'vitamin-c');
    return out;
  }

  Future<void> lookup() async {
    final code = barcode.text.replaceAll(RegExp(r'\D'), '');
    if (code.length < 6) {
      setState(() => error = 'Il codice deve avere almeno 6 cifre.');
      return;
    }
    final state = AppScope.of(context);
    setState(() { busy = true; error = null; info = 'Cerco il prodotto…'; });
    try {
      final result = await state.api.barcode(code);
      if (result['found'] == true) {
        name.text = '${result['name'] ?? name.text}';
        final per100 = (result['per100g'] as Map<String, dynamic>?) ?? <String, dynamic>{};
        if (per100['kcal'] != null) kcal.text = '${per100['kcal']}';
        if (per100['protein'] != null) protein.text = '${per100['protein']}';
        if (per100['carbs'] != null) carbs.text = '${per100['carbs']}';
        if (per100['fat'] != null) fat.text = '${per100['fat']}';
        if (per100['salt'] != null) salt.text = '${per100['salt']}';
        if (per100['sugars'] != null) sugars.text = '${per100['sugars']}';
        if (per100['saturatedFat'] != null) saturatedFat.text = '${per100['saturatedFat']}';
        if (per100['fiber'] != null) fiber.text = '${per100['fiber']}';
        _applyMicros(result['micros']);
        final packageGrams = result['packageGrams'] as num?;
        if (packageGrams != null && packageGrams > 0 && pieceWeight.text.isEmpty) {
          pieceWeight.text = packageGrams.round().toString();
        }
        advanced = true;
        setState(() => info = 'Valori trovati su Open Food Facts. Controllali.');
      } else {
        setState(() => info = 'Prodotto non trovato. Scrivi i valori a mano.');
      }
    } on ApiException catch (exception) {
      setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> searchByName() async {
    final term = searchName.text.trim();
    if (term.length < 3) {
      setState(() => error = 'Scrivi almeno 3 lettere.');
      return;
    }
    final state = AppScope.of(context);
    setState(() { searching = true; error = null; info = 'Cerco su Open Food Facts…'; searchResults = <Map<String, dynamic>>[]; });
    try {
      final result = await state.api.offSearch(term);
      final results = (result['results'] as List<dynamic>?) ?? <dynamic>[];
      setState(() {
        searchResults = results.whereType<Map<String, dynamic>>().toList();
        if (searchResults.isEmpty) { info = 'Nessun risultato trovato.'; }
        else { info = '${searchResults.length} risultati trovati.'; }
      });
    } on ApiException catch (exception) {
      setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  void applyResult(Map<String, dynamic> result) {
    name.text = '${result['name'] ?? name.text}';
    barcode.text = '${result['barcode'] ?? barcode.text}';
    final per100 = (result['per100g'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    if (per100['kcal'] != null) kcal.text = '${per100['kcal']}';
    if (per100['protein'] != null) protein.text = '${per100['protein']}';
    if (per100['carbs'] != null) carbs.text = '${per100['carbs']}';
    if (per100['fat'] != null) fat.text = '${per100['fat']}';
    if (per100['salt'] != null) salt.text = '${per100['salt']}';
    if (per100['sugars'] != null) sugars.text = '${per100['sugars']}';
    if (per100['saturatedFat'] != null) saturatedFat.text = '${per100['saturatedFat']}';
    if (per100['fiber'] != null) fiber.text = '${per100['fiber']}';
    _applyMicros(result['micros']);
    final packageGrams = result['packageGrams'] as num?;
    if (packageGrams != null && packageGrams > 0 && pieceWeight.text.isEmpty) {
      pieceWeight.text = packageGrams.round().toString();
    }
    advanced = true;
    setState(() => info = 'Valori copiati. Controllali e salva.');
  }

  Future<void> scanBarcode() async {
    if (kIsWeb) {
      setState(() => info = 'La scansione barcode non è disponibile sul web.');
      return;
    }
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _BarcodeScannerPage()),
    );
    if (code != null && code.isNotEmpty) {
      barcode.text = code;
      await lookup();
    }
  }

  Future<void> save() async {
    final title = name.text.trim();
    if (title.isEmpty) {
      setState(() => error = 'Scrivi il nome del prodotto.');
      return;
    }

    setState(() { busy = true; error = null; });

    final state = AppScope.of(context);
    final payload = <String, dynamic>{
      'name': title,
      'barcode': barcode.text.trim(),
      'unit': unit,
      'gramsPerPiece': piece?.toString() ?? '',
      'kcal': kcal.text.trim(),
      'protein': protein.text.trim(),
      'carbs': carbs.text.trim(),
      'fat': fat.text.trim(),
      'salt': salt.text.trim(),
      'sugars': sugars.text.trim(),
      'saturatedFat': saturatedFat.text.trim(),
      'fiber': fiber.text.trim(),
      'micros': _microsPayload(),
      'category': category,
      'tags': selectedTags.toList(),
    };

    try {
      await state.api.updateFood(widget.foodId, payload);
      await state.refresh();
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (exception) {
      if (mounted) setState(() { busy = false; error = exception.message; });
    } catch (e) {
      if (mounted) setState(() { busy = false; error = 'Errore: $e'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Modifica prodotto')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Modifica prodotto')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('Nome e barcode', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nome', hintText: 'Es. Yogurt greco'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: barcode,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Barcode (facoltativo)'),
                ),
              ),
              const SizedBox(width: 8),
              if (!kIsWeb)
                IconButton(
                  onPressed: busy ? null : scanBarcode,
                  icon: const Icon(Icons.qr_code_scanner),
                  tooltip: 'Scansiona barcode',
                ),
              OutlinedButton(
                onPressed: busy ? null : lookup,
                child: const Text('Cerca'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Cerca per nome su Open Food Facts', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: searchName,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Nome prodotto', hintText: 'Es. Nutella'),
                  onSubmitted: (_) => searchByName(),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: searching ? null : searchByName,
                child: searching
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Cerca'),
              ),
            ],
          ),
          if (searchResults.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final result in searchResults)
              Card(
                child: ListTile(
                  title: Text('${result['name'] ?? ''}'),
                  subtitle: Text('${result['brand'] ?? ''} · ${result['per100g']?['kcal'] ?? '?'} kcal/100g'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => applyResult(result),
                ),
              ),
          ],
          const SizedBox(height: 20),
          Text('Unità di misura', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'g', label: Text('grammi')),
              ButtonSegment(value: 'ml', label: Text('ml')),
              ButtonSegment(value: 'pz', label: Text('pezzi')),
            ],
            selected: {unit},
            onSelectionChanged: (value) => setState(() => unit = value.first),
          ),
          if (unit == 'pz') ...[
            const SizedBox(height: 12),
            TextField(
              controller: pieceWeight,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Un pezzo pesa (g)'),
            ),
          ],
          const SizedBox(height: 12),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            initiallyExpanded: advanced,
            title: const Text('Valori nutrizionali'),
            subtitle: const Text('Facoltativi, servono per calorie e macro'),
            childrenPadding: const EdgeInsets.only(bottom: 12),
            children: [
              Row(
                children: [
                  Expanded(child: TextField(controller: kcal, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'kcal / 100 g'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: protein, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Proteine'))),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: carbs, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Carboidrati'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: fat, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Grassi'))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: salt, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sale (g)')),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: sugars, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Zuccheri (g)'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: saturatedFat, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Grassi saturi (g)'))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: fiber, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Fibre (g)')),
              const SizedBox(height: 12),
              Text('Micro-nutrienti (mg / 100 g)', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: TextField(controller: microCalcium, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Calcio'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: microIron, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Ferro'))),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: microMagnesium, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Magnesio'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: microPotassium, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Potassio'))),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: microZinc, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Zinco'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: microVitaminC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Vitamina C'))),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Categoria', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Automatica: la stimo dal nome e dai valori. Puoi cambiarla.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: category,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: [
              const DropdownMenuItem(value: '', child: Text('Automatica (stimata)')),
              for (final key in categoryKeys) DropdownMenuItem(value: key, child: Text(categoryName(key))),
            ],
            onChanged: (value) => setState(() => category = value ?? ''),
          ),
          const SizedBox(height: 12),
          Text('Va bene per', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Senza scelta va bene per ogni pasto. Il menu li usa per non mettere il latte a cena.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final tag in mealKeys)
                FilterChip(
                  label: Text(mealName(tag)),
                  selected: selectedTags.contains(tag),
                  onSelected: (on) => setState(() {
                    if (on) { selectedTags.add(tag); }
                    else { selectedTags.remove(tag); }
                  }),
                ),
            ],
          ),
          if (info != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(info!, style: TextStyle(color: scheme.onSurfaceVariant)),
            ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(error!, style: TextStyle(color: scheme.error)),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: busy ? null : save,
            child: busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Salva modifiche'),
          ),
        ],
      ),
    );
  }
}

class _BarcodeScannerPage extends StatefulWidget {
  const _BarcodeScannerPage();

  @override
  State<_BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<_BarcodeScannerPage> {
  bool _found = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scansiona barcode')),
      body: MobileScanner(
        onDetect: (capture) {
          if (_found) return;
          final barcodes = capture.barcodes;
          for (final barcode in barcodes) {
            final value = barcode.rawValue;
            if (value != null && value.isNotEmpty) {
              _found = true;
              Navigator.of(context).pop(value);
              return;
            }
          }
        },
      ),
    );
  }
}
