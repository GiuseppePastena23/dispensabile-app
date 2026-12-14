import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../api.dart';
import '../format.dart';
import '../main.dart';

class AddFoodPage extends StatefulWidget {
  const AddFoodPage({super.key, this.initialName});

  /// Nome già scritto: arriva dallo scontrino.
  final String? initialName;

  @override
  State<AddFoodPage> createState() => _AddFoodPageState();
}

class _AddFoodPageState extends State<AddFoodPage> {
  final name = TextEditingController();
  final barcode = TextEditingController();
  final amount = TextEditingController();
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
  // Categoria stimata dal server: la mostro al posto di "stimata".
  String? guessed;
  Timer? guessTimer;
  bool opened = false;
  DateTime? expiry;
  String? info;
  String? error;
  bool busy = false;
  bool advanced = false;
  final _nutritionTile = ExpansibleController();
  final selectedTags = <String>{};
  List<Map<String, dynamic>> searchResults = <Map<String, dynamic>>[];
  bool searching = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialName?.trim() ?? '';
    if (initial.isEmpty) return;
    name.text = initial;
    searchName.text = initial;
    // Cerco subito su Open Food Facts: i valori arrivano da soli.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) searchByName();
    });
  }

  /// Chiedo al server che categoria esce dal nome, dopo una breve pausa.
  void scheduleGuess() {
    guessTimer?.cancel();
    guessTimer = Timer(const Duration(milliseconds: 700), guessCategory);
  }

  Future<void> guessCategory() async {
    final text = name.text.trim();
    if (text.length < 3) {
      if (mounted && guessed != null) setState(() => guessed = null);
      return;
    }
    if (!mounted) return;

    num? number(TextEditingController controller) =>
        double.tryParse(controller.text.replaceAll(',', '.'));

    try {
      final key = await AppScope.of(context).api.guessCategory(
            text,
            kcal: number(kcal),
            protein: number(protein),
            carbs: number(carbs),
            fat: number(fat),
          );
      if (mounted && key != null) setState(() => guessed = key);
    } on ApiException {
      // Senza risposta resta "Automatica (stimata)".
    }
  }

  @override
  void dispose() {
    guessTimer?.cancel();
    for (final controller in [
      name, barcode, amount, pieceWeight, kcal, protein, carbs, fat, salt, sugars, saturatedFat, fiber,
      microCalcium, microIron, microMagnesium, microPotassium, microZinc, microVitaminC, searchName,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  double? get piece => double.tryParse(pieceWeight.text.replaceAll(',', '.'));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Il nome cambia: la categoria stimata si aggiorna da sola.
    name.removeListener(scheduleGuess);
    name.addListener(scheduleGuess);
    scheduleGuess();
  }

  Future<void> lookup() async {
    final code = barcode.text.replaceAll(RegExp(r'\D'), '');
    if (code.length < 6) {
      setState(() => error = 'Il codice deve avere almeno 6 cifre.');
      return;
    }
    final state = AppScope.of(context);
    setState(() {
      busy = true;
      error = null;
      info = 'Cerco il prodotto…';
    });
    try {
      final result = await state.api.barcode(code);
      final existing = result['existingId'];
      if (existing != null) {
        Map<String, dynamic>? found;
        for (final item in state.foods.whereType<Map<String, dynamic>>()) {
          if (item['id'] == existing) {
            found = item;
            break;
          }
        }
        if (found != null) {
          name.text = '${found['name'] ?? ''}';
          kcal.text = '${found['kcal'] ?? ''}';
          protein.text = '${found['protein'] ?? ''}';
          carbs.text = '${found['carbs'] ?? ''}';
          fat.text = '${found['fat'] ?? ''}';
          salt.text = '${found['salt'] ?? ''}';
          sugars.text = '${found['sugars'] ?? ''}';
          saturatedFat.text = '${found['saturatedFat'] ?? ''}';
          fiber.text = '${found['fiber'] ?? ''}';
          _applyMicros(found['micros']);
          advanced = true;
          _nutritionTile.expand();
        }
        setState(() => info = 'Prodotto già in dispensa. Aggiungi solo la quantità.');
      } else if (result['found'] == true) {
        name.text = '${result['name'] ?? ''}';
        final per100 = (result['per100g'] as Map<String, dynamic>?) ?? <String, dynamic>{};
        kcal.text = per100['kcal']?.toString() ?? '';
        protein.text = per100['protein']?.toString() ?? '';
        carbs.text = per100['carbs']?.toString() ?? '';
        fat.text = per100['fat']?.toString() ?? '';
        salt.text = per100['salt']?.toString() ?? '';
        sugars.text = per100['sugars']?.toString() ?? '';
        saturatedFat.text = per100['saturatedFat']?.toString() ?? '';
        fiber.text = per100['fiber']?.toString() ?? '';
        _applyMicros(result['micros']);
        final packageGrams = result['packageGrams'] as num?;
        if (packageGrams != null && packageGrams > 0 && amount.text.isEmpty) {
          amount.text = packageGrams.round().toString();
        }
        advanced = true;
        _nutritionTile.expand();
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
    setState(() {
      searching = true;
      error = null;
      info = 'Cerco su Open Food Facts…';
      searchResults = <Map<String, dynamic>>[];
    });
    try {
      var result = await state.api.offSearch(term);
      var results = (result['results'] as List<dynamic>?) ?? <dynamic>[];

      // La frase intera spesso non dà nulla: riprovo con la prima parola.
      if (results.isEmpty && term.contains(' ')) {
        final short = term.split(RegExp(r'\s+')).first;
        if (short.length >= 3) {
          result = await state.api.offSearch(short);
          results = (result['results'] as List<dynamic>?) ?? <dynamic>[];
        }
      }

      setState(() {
        searchResults = results.whereType<Map<String, dynamic>>().toList();
        if (searchResults.isEmpty) {
          info = 'Nessun risultato trovato.';
        } else {
          info = '${searchResults.length} risultati trovati.';
        }
      });
    } on ApiException catch (exception) {
      setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  /// Copia i micro-nutrienti trovati nei campi.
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

  /// Micro-nutrienti scritti a mano, solo se hanno un valore.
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

  void applyResult(Map<String, dynamic> result) {
    name.text = '${result['name'] ?? ''}';
    barcode.text = '${result['barcode'] ?? ''}';
    final per100 = (result['per100g'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    kcal.text = per100['kcal']?.toString() ?? '';
    protein.text = per100['protein']?.toString() ?? '';
    carbs.text = per100['carbs']?.toString() ?? '';
    fat.text = per100['fat']?.toString() ?? '';
    salt.text = per100['salt']?.toString() ?? '';
    sugars.text = per100['sugars']?.toString() ?? '';
    saturatedFat.text = per100['saturatedFat']?.toString() ?? '';
    fiber.text = per100['fiber']?.toString() ?? '';
    _applyMicros(result['micros']);
    final packageGrams = result['packageGrams'] as num?;
    if (packageGrams != null && packageGrams > 0 && amount.text.isEmpty) {
      amount.text = packageGrams.round().toString();
    }
    advanced = true;
    _nutritionTile.expand();
    setState(() => info = 'Valori copiati. Controllali e salva.');
  }

  Future<void> readLabel() async {
    if (kIsWeb) {
      setState(() => info = 'La lettura etichetta non è disponibile sul web.');
      return;
    }
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.camera);
    if (file == null) return;
    setState(() {
      busy = true;
      info = 'Leggo l\'etichetta…';
    });
    try {
      final input = InputImage.fromFilePath(file.path);
      final recognizer = TextRecognizer();
      final result = await recognizer.processImage(input);
      await recognizer.close();
      final lines = result.text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
      if (lines.isNotEmpty) {
        name.text = lines.first;
        _fillMacros(result.text);
        advanced = true;
        _nutritionTile.expand();
        setState(() => info = 'Testo riconosciuto. Controlla i valori.');
      } else {
        setState(() => info = 'Nessun testo riconosciuto.');
      }
    } catch (e) {
      setState(() => error = 'Errore lettura etichetta.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Cerca un numero vicino a una parola chiave dell'etichetta.
  double? _valueNear(String text, List<String> keys) {
    final lower = text.toLowerCase();
    for (final key in keys) {
      final escaped = RegExp.escape(key);
      final pattern = RegExp(
        '([0-9]+(?:[.,][0-9]+)?)\\s*$escaped|$escaped\\s*([0-9]+(?:[.,][0-9]+)?)',
      );
      final match = pattern.firstMatch(lower);
      final raw = match?.group(1) ?? match?.group(2);
      final value = raw == null ? null : double.tryParse(raw.replaceAll(',', '.'));
      if (value != null) return value;
    }
    return null;
  }

  /// Riempie calorie e macro dal testo letto sull'etichetta.
  void _fillMacros(String text) {
    final kcalValue = _valueNear(text, ['kcal']);
    if (kcalValue != null) {
      kcal.text = kcalValue.round().toString();
    } else {
      final kj = _valueNear(text, ['kj', 'kilojoule']);
      if (kj != null) kcal.text = (kj / 4.184).round().toString();
    }
    final proteinValue = _valueNear(text, ['proteine', 'protein']);
    if (proteinValue != null) protein.text = proteinValue.toString();
    final carbsValue = _valueNear(text, ['carboidrati', 'carbohydrates']);
    if (carbsValue != null) carbs.text = carbsValue.toString();
    final fatValue = _valueNear(text, ['grassi', 'fat']);
    if (fatValue != null) fat.text = fatValue.toString();
    final saltValue = _valueNear(text, ['sale', 'salt']);
    if (saltValue != null) salt.text = saltValue.toString();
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
    final state = AppScope.of(context);
    final title = name.text.trim();
    if (title.isEmpty) {
      setState(() => error = 'Scrivi il nome del prodotto.');
      return;
    }

    final quantity = double.tryParse(amount.text.replaceAll(',', '.'));
    if (quantity == null || quantity <= 0) {
      setState(() => error = 'Scrivi quanto ne hai comprato.');
      return;
    }

    double? originalGrams;
    if (opened) {
      originalGrams = double.tryParse(pieceWeight.text.replaceAll(',', '.'));
      if (originalGrams == null || originalGrams <= 0) {
        setState(() => error = 'Scrivi la quantità originale.');
        return;
      }
      if (originalGrams < quantity) {
        setState(() => error = 'La quantità originale deve essere maggiore o uguale a quella rimanente.');
        return;
      }
    }

    // Check for duplicate name
    final existingNames = state.foods
        .whereType<Map<String, dynamic>>()
        .map((f) => '${f['name']}'.toLowerCase().trim())
        .toSet();
    if (existingNames.contains(title.toLowerCase().trim())) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Prodotto già esistente'),
          content: Text('Esiste già un prodotto chiamato "$title". Vuoi crearne un altro comunque?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Annulla')),
            FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Crea comunque')),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    final gramsPerPiece = opened ? null : piece;
    if (!opened && unit == 'pz' && (gramsPerPiece == null || gramsPerPiece <= 0)) {
      setState(() => error = 'Scrivi quanto pesa un pezzo.');
      return;
    }

    final purchaseGrams = opened ? quantity : (unit == 'pz' ? quantity * gramsPerPiece! : quantity);

    setState(() {
      busy = true;
      error = null;
    });

    final ok = await state.addFood({
      'name': title,
      'barcode': barcode.text.trim(),
      'unit': unit == 'pz' ? 'g' : unit,
      'gramsPerPiece': gramsPerPiece?.toString() ?? '',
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
      'purchase': {
        'grams': purchaseGrams.toString(),
        'initialGrams': opened ? originalGrams.toString() : null,
        'expiresOn': expiry?.toIso8601String().substring(0, 10),
      },
    });

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        busy = false;
        error = state.error ?? 'Non sono riuscito a salvare.';
      });
    }
  }

  bool _hasData() {
    return name.text.trim().isNotEmpty ||
        barcode.text.trim().isNotEmpty ||
        amount.text.trim().isNotEmpty ||
        pieceWeight.text.trim().isNotEmpty ||
        kcal.text.trim().isNotEmpty ||
        protein.text.trim().isNotEmpty ||
        carbs.text.trim().isNotEmpty ||
        fat.text.trim().isNotEmpty ||
        salt.text.trim().isNotEmpty ||
        searchName.text.trim().isNotEmpty ||
        searchResults.isNotEmpty ||
        selectedTags.isNotEmpty ||
        expiry != null ||
        opened;
  }

  Future<bool> _confirmLeave() async {
    if (!_hasData()) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Uscire senza salvare?'),
        content: const Text('Hai inserito dei dati. Se esci ora li perdi.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Resta')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Esci')),
        ],
      ),
    );
    return leave == true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (await _confirmLeave()) {
          if (mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
      appBar: AppBar(title: const Text('Nuovo prodotto')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('1. Cosa hai comprato', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nome', hintText: 'Es. Yogurt greco'),
          ),
          const SizedBox(height: 12),
          // Barcode row with scan button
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
              if (!kIsWeb)
                IconButton(
                  onPressed: busy ? null : readLabel,
                  icon: const Icon(Icons.document_scanner_outlined),
                  tooltip: 'Leggi etichetta',
                ),
              OutlinedButton(
                onPressed: busy ? null : lookup,
                child: const Text('Cerca'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Search by name on Open Food Facts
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
          Text('2. Quanto ne hai comprato', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Prodotto già aperto'),
            subtitle: const Text('Hai già usato parte del contenuto'),
            value: opened,
            onChanged: (value) => setState(() => opened = value),
          ),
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
          const SizedBox(height: 12),
          if (opened) ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Quanto ne resta'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: pieceWeight,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Quantità originale'),
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: unit == 'pz' ? 'Pezzi comprati' : unit == 'ml' ? 'Millilitri' : 'Grammi',
                    ),
                  ),
                ),
                if (unit == 'pz') ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: pieceWeight,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Un pezzo pesa (g)'),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 12),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: const Icon(Icons.event_outlined),
            title: Text(expiry == null ? 'Scadenza (facoltativa)' : 'Scade il ${expiry!.day}/${expiry!.month}/${expiry!.year}'),
            trailing: expiry == null
                ? null
                : IconButton(
                    onPressed: () => setState(() => expiry = null),
                    icon: const Icon(Icons.close, size: 18),
                  ),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: expiry ?? now,
                firstDate: now.subtract(const Duration(days: 1)),
                lastDate: now.add(const Duration(days: 3650)),
              );
              if (picked != null) setState(() => expiry = picked);
            },
          ),
          const SizedBox(height: 8),
          ExpansionTile(
            controller: _nutritionTile,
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
            guessed == null
                ? 'Automatica: la stimo dal nome e dai valori. Puoi cambiarla.'
                : 'Categoria stimata: ${categoryName(guessed)}. Puoi cambiarla.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: category,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: [
              DropdownMenuItem(
                value: '',
                child: Text(guessed == null ? 'Automatica (stimata)' : 'Automatica (${categoryName(guessed)})'),
              ),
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
                    if (on) {
                      selectedTags.add(tag);
                    } else {
                      selectedTags.remove(tag);
                    }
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
                : const Text('Salva in dispensa'),
          ),
        ],
      ),
      ),
    );
  }
}

// Barcode scanner page using mobile_scanner.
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
