// Legge totale e negozio dal testo di uno scontrino.
// Il totale è solo una proposta: l'utente lo controlla prima di salvare.

class ReceiptText {
  const ReceiptText({this.total, this.store});

  final double? total;
  final String? store;
}

// Righe che non sono il totale pagato: resto, contante, sconto, IVA.
final _notMoney = RegExp(r'RESTO|CONTANTE|PAGATO|SCONTO|IVA');
// "TOTALE ARTICOLI 12" è un conteggio, non soldi.
final _notTotal = RegExp(r'TOTALE\s+(ARTICOLI|PEZZI|ART|IVA)');
final _amountToken = RegExp(r'\d[\d.,]*\d|\d');
final _hasLetters = RegExp(r'[A-Za-zÀ-ÿ]{3}');
final _looksLikeDate = RegExp(r'\d{2}[/:.]\d{2}');

const _storeStops = [
  'SCONTRINO',
  'DOCUMENTO',
  'COMMERCIALE',
  'TOTALE',
  'P.IVA',
  'C.F.',
  'VIA ',
  'TEL',
  'FAX',
];

/// Importo scritto come 45,30 oppure 45.30 oppure 1.234,56.
double? _toDouble(String token) {
  var cleaned = token.trim();
  if (cleaned.isEmpty) return null;

  final hasComma = cleaned.contains(',');
  final hasDot = cleaned.contains('.');
  final plainDigits = !hasComma && !hasDot;
  // Anni, codici e numeri lunghi non sono importi.
  if (plainDigits && cleaned.length > 3) return null;

  if (hasComma && hasDot) {
    // L'ultimo separatore è quello decimale.
    if (cleaned.lastIndexOf(',') > cleaned.lastIndexOf('.')) {
      cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
    } else {
      cleaned = cleaned.replaceAll(',', '');
    }
  } else if (hasComma) {
    final parts = cleaned.split(',');
    if (parts.length > 2) {
      final last = parts.removeLast();
      cleaned = '${parts.join()}.$last'.replaceAll(',', '');
    } else {
      cleaned = cleaned.replaceAll(',', '.');
    }
  } else if (hasDot) {
    final parts = cleaned.split('.');
    if (parts.length > 2) {
      final last = parts.removeLast();
      cleaned = last.length == 2 ? '${parts.join()}.$last' : parts.join() + last;
    }
  }

  final value = double.tryParse(cleaned);
  if (value == null || value <= 0 || value >= 1000000) return null;
  return value;
}

List<double> _amounts(String line) {
  final out = <double>[];
  for (final match in _amountToken.allMatches(line)) {
    final value = _toDouble(match.group(0)!);
    if (value != null) out.add(value);
  }
  return out;
}

// Importo scritto subito dopo TOTALE (o TOT.).
double? _totalFromLine(String upper) {
  var at = upper.lastIndexOf('TOTALE');
  var skip = 6;
  final short = upper.lastIndexOf('TOT.');
  if (short > at) {
    at = short;
    skip = 4;
  }
  if (at < 0) return null;
  final amounts = _amounts(upper.substring(at + skip));
  return amounts.isEmpty ? null : amounts.first;
}

ReceiptText parseReceipt(String raw) {
  final lines = raw
      .split(RegExp(r'\r?\n'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  // Riga del totale: prima "COMPLESSIVO", poi l'ultima con TOTALE e un importo.
  // Anche "di cui IVA" sulla stessa riga va bene: conta il primo importo dopo
  // TOTALE.
  double? total;
  double? last;
  for (final line in lines.reversed) {
    final upper = line.toUpperCase();
    if (_notTotal.hasMatch(upper)) continue;
    final value = _totalFromLine(upper);
    if (value == null) continue;
    last ??= value;
    if (upper.contains('COMPLESSIVO')) {
      total = value;
      break;
    }
  }
  total ??= last;

  // Nessun TOTALE: prendo l'importo più alto in fondo allo scontrino.
  if (total == null) {
    final tail = lines.length > 8 ? lines.sublist(lines.length - 8) : lines;
    for (final line in tail) {
      final upper = line.toUpperCase();
      if (_notMoney.hasMatch(upper) || _notTotal.hasMatch(upper)) continue;
      for (final value in _amounts(upper)) {
        if (total == null || value > total) total = value;
      }
    }
  }

  String? store;
  for (final line in lines.take(3)) {
    final clean = line
        .replaceAll(RegExp(r"[^A-Za-zÀ-ÿ0-9 &.'-]"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.length < 3 || clean.length > 40) continue;
    if (!_hasLetters.hasMatch(clean)) continue;
    if (_looksLikeDate.hasMatch(clean)) continue;
    final upper = clean.toUpperCase();
    if (_storeStops.any(upper.contains)) continue;
    store = clean;
    break;
  }

  return ReceiptText(total: total, store: store);
}

/// Un pezzo di testo letto dallo scontrino, con la sua posizione nella foto.
typedef TextRow = ({double top, double bottom, double left, double right, String text});

/// Totale letto dalla posizione: l'importo sulla stessa riga di TOTALE,
/// il più vicino a destra. Così il contante più in basso non lo confonde.
double? _totalNearLabel(List<TextRow> rows) {
  ({bool clear, double gap, double value})? found;
  for (final label in rows) {
    final upper = label.text.toUpperCase();
    // Solo "TOTALE", "TOT." e "COMPLESSIVO". "TOT.SC." è uno sconto.
    final clear = upper.startsWith('COMPLES');
    final total = clear || upper.startsWith('TOTALE') || (upper.startsWith('TOT.') && !upper.startsWith('TOT.SC'));
    if (!total) continue;
    if (_notTotal.hasMatch(upper)) continue;
    final height = label.bottom - label.top;
    final centerY = (label.top + label.bottom) / 2;

    for (final row in rows) {
      final value = _toDouble(row.text);
      if (value == null || row.left < label.right) continue;
      if (((row.top + row.bottom) / 2 - centerY).abs() > height * 0.6) continue;

      final gap = row.left - label.right;
      if (found == null || (clear && !found.clear) || (clear == found.clear && gap < found.gap)) {
        found = (clear: clear, gap: gap, value: value);
      }
    }
  }
  return found?.value;
}

// Righe che non sono prodotti: totali, pagamenti, carte fedeltà, intestazioni.
final _itemStop = RegExp(
  r'TOTALE|RESTO|CONTANTE|PAGATO|PAGAMENTO|SCONTO|SUBTOTALE|IVA|DESCRIZIONE|DOCUMENTO|'
  r'IMPORTO|GRAZIE|SCONTRINO|MATRICOLA|CASSA|TEL|P\.IVA|C\.F|VIA |NUMERO|DATA|VENTILAZIONE|'
  r'VENDITA|PRESTAZIO|COMMERCIALE|CARTA|TESSERA|PUNTI|SALDO|CLIENTE|OPERATORE|BANCOMAT',
);

// Le carte fedeltà hanno numeri lunghi attaccati al nome.
final _longDigits = RegExp(r'\d{5,}');

/// Un prodotto dello scontrino: nome e, se lo leggo, prezzo.
class ReceiptItem {
  const ReceiptItem(this.name, [this.price, this.copies = 1]);

  final String name;
  final double? price;

  /// Quante volte lo stesso prodotto appare nello scontrino.
  final int copies;
}

double _round2(double value) => (value * 100).round() / 100;

/// Lo stesso prodotto letto due volte (nomi uguali o molto simili) diventa una
/// riga sola, con la somma dei prezzi. Poi lo correggi se serve.
List<ReceiptItem> mergeSimilarProducts(List<ReceiptItem> items) {
  final out = <ReceiptItem>[];

  for (final item in items) {
    final index = out.indexWhere((other) => _nameScore(other.name, item.name) >= 0.8);
    if (index < 0) {
      out.add(item);
      continue;
    }

    final other = out[index];
    final price = other.price == null && item.price == null
        ? null
        : _round2((other.price ?? 0) + (item.price ?? 0));
    out[index] = ReceiptItem(
      item.name.length > other.name.length ? item.name : other.name,
      price,
      other.copies + item.copies,
    );
  }

  return out;
}

// Ultimo importo della riga: di solito è il prezzo del prodotto.
double? _lastAmount(String line) {
  double? found;
  for (final match in _amountToken.allMatches(line)) {
    final value = _toDouble(match.group(0)!);
    if (value != null) found = value;
  }
  return found;
}

// Nome pulito della riga, o null se non è un prodotto.
String? _itemName(String line) {
  final text = line
      .replaceAll(RegExp(r'\b\d{1,3},\d{2}\b'), ' ')
      .replaceAll(RegExp(r'\b\d{1,2},\d\s*%'), ' ')
      .replaceAll(_longDigits, ' ')
      .replaceAll(RegExp(r'[€*]'), ' ')
      .replaceAll(RegExp(r'\b(VI|AL)\b'), ' ')
      .replaceAll(RegExp("[^\\w\\sÀ-ÿ.'-]"), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  if (text.length < 3 || text.length > 40) return null;
  if (!_hasLetters.hasMatch(text)) return null;
  if (_itemStop.hasMatch(text.toUpperCase())) return null;
  if (_looksLikeDate.hasMatch(text)) return null;
  return text;
}

/// Cosa è stato comprato: nome e prezzo letti dalla stessa riga.
List<ReceiptItem> parseReceiptProducts(List<String> lines) {
  final out = <ReceiptItem>[];
  final seen = <String>{};

  // I prodotti iniziano dopo la riga "DESCRIZIONE": prima c'è il negozio.
  var start = 0;
  for (var index = 0; index < lines.length; index += 1) {
    if (lines[index].toUpperCase().contains('DESCRIZION')) {
      start = index + 1;
      break;
    }
  }

  for (final line in lines.skip(start)) {
    final name = _itemName(line);
    if (name == null) continue;
    if (!seen.add(name.toUpperCase())) continue;
    out.add(ReceiptItem(name, _lastAmount(line)));
    if (out.length >= 60) break;
  }
  return out;
}

/// Cosa è stato comprato: i nomi delle righe, senza prezzi né IVA.
List<String> parseReceiptItems(List<String> lines) =>
    [for (final item in parseReceiptProducts(lines)) item.name];

// Un importo da solo: "2,49". Non "10,0%" e non "3 x 1,20".
final _priceOnly = RegExp(r'^\d{1,4}[.,]\d{2}$');

/// Nome e prezzo dai pezzi letti: il prezzo è l'importo più vicino a destra,
/// sulla stessa riga del nome. Così conta la posizione, non l'ordine.
List<ReceiptItem> parseReceiptProductsFromRows(List<TextRow> rows) {
  final lines = _mergedLines(rows);

  final names = <String>[];
  final tops = <double>[];
  final rights = <double>[];
  final heights = <double>[];
  final prices = <double?>[];

  // I prodotti iniziano dopo la riga "DESCRIZIONE": prima c'è il negozio.
  double? descriptionTop;
  for (final line in lines) {
    if (line.text.toUpperCase().contains('DESCRIZION')) descriptionTop = line.top;
  }

  for (final line in lines) {
    if (descriptionTop != null && line.top <= descriptionTop) continue;
    final name = _itemName(line.text);
    if (name == null) continue;
    if (names.any((other) => other.toUpperCase() == name.toUpperCase())) continue;
    names.add(name);
    tops.add((line.top + line.bottom) / 2);
    rights.add(line.right);
    heights.add(line.bottom - line.top);
    prices.add(_lastAmount(line.text));
  }

  // Importi da soli, in una colonna a destra dei nomi.
  final amountCenter = <double>[];
  final amountLeft = <double>[];
  final amountValue = <double>[];
  for (final row in rows) {
    if (!_priceOnly.hasMatch(row.text.trim())) continue;
    final value = _toDouble(row.text.trim());
    if (value == null) continue;
    amountCenter.add((row.top + row.bottom) / 2);
    amountLeft.add(row.left);
    amountValue.add(value);
  }
  final used = List<bool>.filled(amountValue.length, false);

  for (var index = 0; index < names.length; index += 1) {
    if (prices[index] != null) continue;
    final limit = heights[index] > 18 ? heights[index] : 18;
    var best = -1;
    var bestGap = double.infinity;
    for (var at = 0; at < amountValue.length; at += 1) {
      if (used[at]) continue;
      if (amountLeft[at] < rights[index]) continue;
      final delta = (amountCenter[at] - tops[index]).abs();
      if (delta > limit) continue;
      if (delta < bestGap) {
        bestGap = delta;
        best = at;
      }
    }
    if (best >= 0) {
      used[best] = true;
      prices[index] = amountValue[best];
    }
  }

  return [for (var index = 0; index < names.length; index += 1) ReceiptItem(names[index], prices[index])];
}

// Quanto due nomi si somigliano: stesso inizio, da 0 a 1.
double _nameScore(String first, String second) {
  final left = _plain(first);
  final right = _plain(second);
  if (left.isEmpty || right.isEmpty) return 0;
  final shortest = left.length < right.length ? left.length : right.length;
  var common = 0;
  while (common < shortest && left[common] == right[common]) {
    common += 1;
  }
  final longest = left.length > right.length ? left.length : right.length;
  return common / longest;
}

bool _similar(String first, String second) => _nameScore(first, second) >= 0.5;

/// Il nome del negozio non è un prodotto: lo tolgo dall'elenco.
List<ReceiptItem> dropStoreLines(List<ReceiptItem> items, String? store) {
  final name = (store ?? '').trim();
  if (name.isEmpty) return items;
  return [for (final item in items) if (!_similar(item.name, name)) item];
}

/// Prezzi già visti per prodotti simili: li propongo dove lo scontrino non li
/// dà. Il prezzo lo correggi sempre nella finestra della spesa.
List<ReceiptItem> fillKnownPrices(List<ReceiptItem> items, Map<String, double> known) {
  if (known.isEmpty) return items;

  return [
    for (final item in items)
      if (item.price == null) ReceiptItem(item.name, _knownPrice(item.name, known)) else item,
  ];
}

double? _knownPrice(String name, Map<String, double> known) {
  double? best;
  var bestScore = 0.0;
  for (final entry in known.entries) {
    final score = _nameScore(name, entry.key);
    if (score > bestScore) {
      bestScore = score;
      best = entry.value;
    }
  }
  return bestScore >= 0.8 ? best : null;
}

/// Nomi del ritaglio di sinistra al posto dei nomi letti, ma con gli stessi
/// prezzi. Vale solo se i prodotti sono gli stessi, uno per uno.
List<ReceiptItem> renameItems(List<ReceiptItem> items, List<String> names) {
  if (names.isEmpty || names.length != items.length) return items;
  return [
    for (var index = 0; index < items.length; index += 1)
      ReceiptItem(
        _similar(names[index], items[index].name) ? names[index] : items[index].name,
        items[index].price,
      ),
  ];
}

String _plain(String value) => value
    .toUpperCase()
    .replaceAll(RegExp(r'[^A-Z0-9 ]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Negozio già visto, se lo scontrino lo contiene. Serve a correggere il nome
/// letto dal logo (es. "weilll" diventa il negozio salvato prima).
String? matchStore(List<String> lines, List<String> known) {
  if (known.isEmpty) return null;
  final text = _plain(lines.take(10).join(' '));
  final joined = text.replaceAll(' ', '');
  if (joined.isEmpty) return null;

  String? best;
  var bestScore = 0;
  for (final store in known) {
    final name = _plain(store);
    final compact = name.replaceAll(' ', '');
    if (compact.isEmpty) continue;

    var score = 0;
    if (compact.length >= 4 && joined.contains(compact)) {
      score = 100 + compact.length; // nome intero nello scontrino
    } else if (compact.length >= 5 && joined.contains(compact.substring(0, 5))) {
      score = 50; // inizio del nome: "SOLE3" per Sole365
    } else {
      for (final word in name.split(' ')) {
        if (word.length >= 4 && text.contains(word)) score += 10;
      }
    }
    if (score > bestScore) {
      bestScore = score;
      best = store;
    }
  }
  return bestScore >= 10 ? best : null;
}

/// Totale dalla posizione; se non lo trovo, dalle regole sul testo.
ReceiptText parseReceiptRows(List<TextRow> rows) {
  final byText = parseReceipt(mergeReceiptRows(rows));
  return ReceiptText(total: _totalNearLabel(rows) ?? byText.total, store: byText.store);
}

/// Unisce i pezzi sulla stessa riga: i nomi sono a sinistra, gli importi a
/// destra, e ML Kit li legge come due colonne. Tiene la banda verticale e il
/// bordo destro: servono per cercare il prezzo.
typedef MergedLine = ({double top, double bottom, double right, String text});

List<MergedLine> _mergedLines(List<TextRow> rows) {
  final sorted = [...rows]..sort((a, b) => a.top.compareTo(b.top));
  final lines = <MergedLine>[];
  var index = 0;
  while (index < sorted.length) {
    final group = [sorted[index]];
    final top = sorted[index].top;
    var bottom = sorted[index].bottom;
    var next = index + 1;
    while (next < sorted.length) {
      final row = sorted[next];
      // Unisco solo se le due righe si sovrappongono davvero: così un riquadro
      // alto non si porta dietro la riga dopo.
      final overlap = (row.bottom < bottom ? row.bottom : bottom) - (row.top > top ? row.top : top);
      final shortest = row.bottom - row.top < bottom - top ? row.bottom - row.top : bottom - top;
      if (overlap < shortest * 0.4) break;
      group.add(row);
      if (row.bottom > bottom) bottom = row.bottom;
      next += 1;
    }
    group.sort((a, b) => a.left.compareTo(b.left));
    lines.add((
      top: top,
      bottom: bottom,
      right: group.last.right,
      text: group.map((row) => row.text).join(' '),
    ));
    index = next;
  }
  return lines;
}

String mergeReceiptRows(List<TextRow> rows) =>
    _mergedLines(rows).map((line) => line.text).join('\n');
