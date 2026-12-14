// Legge totale e negozio dal testo di uno scontrino.
// Il totale è solo una proposta: l'utente lo controlla prima di salvare.

class ReceiptText {
  const ReceiptText({this.total, this.store});

  final double? total;
  final String? store;
}

// Righe da non usare: non sono il totale pagato.
final _ignore = RegExp(r'RESTO|CONTANTE|PAGATO|SCONTO|IVA|TOTALE\s+(ARTICOLI|PEZZI|ART)');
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

ReceiptText parseReceipt(String raw) {
  final lines = raw
      .split(RegExp(r'\r?\n'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  double? total;

  // Ultima riga con TOTALE: di solito è il totale pagato.
  for (final line in lines.reversed) {
    final upper = line.toUpperCase();
    if (!upper.contains('TOTALE') && !upper.contains('TOT.')) continue;
    if (_ignore.hasMatch(upper)) continue;
    final amounts = _amounts(upper);
    if (amounts.isEmpty) continue;
    total = amounts.last;
    break;
  }

  // Nessun TOTALE: prendo l'importo più alto in fondo allo scontrino.
  if (total == null) {
    final tail = lines.length > 8 ? lines.sublist(lines.length - 8) : lines;
    for (final line in tail) {
      final upper = line.toUpperCase();
      if (_ignore.hasMatch(upper)) continue;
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
