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

// Righe che non sono prodotti: totali, pagamenti, intestazioni.
final _itemStop = RegExp(
  r'TOTALE|RESTO|CONTANTE|PAGATO|PAGAMENTO|SCONTO|SUBTOTALE|IVA|DESCRIZIONE|DOCUMENTO|'
  r'IMPORTO|GRAZIE|SCONTRINO|MATRICOLA|CASSA|TEL|P\.IVA|C\.F|VIA |NUMERO|DATA|VENTILAZIONE|'
  r'VENDITA|PRESTAZIO|COMMERCIALE',
);

/// Un prodotto dello scontrino: nome e, se lo leggo, prezzo.
class ReceiptItem {
  const ReceiptItem(this.name, [this.price]);

  final String name;
  final double? price;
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

/// Nomi letti dal ritaglio di sinistra, con il prezzo preso dalla riga intera.
List<ReceiptItem> mergeProductNames(List<String> names, List<ReceiptItem> priced) {
  if (names.isEmpty) return priced;
  final left = [...priced];
  final out = <ReceiptItem>[];

  for (final name in names) {
    final key = _plain(name);
    var bestIndex = -1;
    var bestScore = 0.0;
    for (var index = 0; index < left.length; index += 1) {
      final other = _plain(left[index].name);
      if (key.isEmpty || other.isEmpty) continue;
      var common = 0;
      final shortest = key.length < other.length ? key.length : other.length;
      while (common < shortest && key[common] == other[common]) {
        common += 1;
      }
      final longest = key.length > other.length ? key.length : other.length;
      final score = common / longest;
      if (score > bestScore) {
        bestScore = score;
        bestIndex = index;
      }
    }

    double? price;
    if (bestIndex >= 0 && bestScore >= 0.5) price = left.removeAt(bestIndex).price;
    out.add(ReceiptItem(name, price));
  }
  return out;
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
/// destra, e ML Kit li legge come due colonne.
String mergeReceiptRows(List<TextRow> rows) {
  final sorted = [...rows]..sort((a, b) => a.top.compareTo(b.top));
  final lines = <String>[];
  var index = 0;
  while (index < sorted.length) {
    final group = [sorted[index]];
    var bottom = sorted[index].bottom;
    var next = index + 1;
    while (next < sorted.length && sorted[next].top < bottom) {
      group.add(sorted[next]);
      if (sorted[next].bottom > bottom) bottom = sorted[next].bottom;
      next += 1;
    }
    group.sort((a, b) => a.left.compareTo(b.left));
    lines.add(group.map((row) => row.text).join(' '));
    index = next;
  }
  return lines.join('\n');
}
