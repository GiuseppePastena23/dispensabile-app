const mealKeys = ['colazione', 'pranzo', 'cena', 'spuntino'];

const mealNames = {
  'colazione': 'Colazione',
  'pranzo': 'Pranzo',
  'cena': 'Cena',
  'spuntino': 'Spuntino',
};

// Categoria dell'alimento. Il server la stima, l'utente può cambiarla.
const categoryKeys = ['protein', 'carb', 'veg', 'fruit', 'dairy', 'nuts', 'fat', 'sweet', 'other'];

const categoryNames = {
  'protein': 'Proteico',
  'carb': 'Carboidrato',
  'veg': 'Contorno',
  'fruit': 'Frutta',
  'dairy': 'Latticino',
  'nuts': 'Frutta secca',
  'fat': 'Grasso',
  'sweet': 'Dolce o topping',
  'other': 'Altro',
};

String categoryName(String? key) => categoryNames[key ?? ''] ?? 'Altro';

// Micro-nutrienti salvati da Open Food Facts (per 100 g).
const microLabels = {
  'calcium': 'Calcio',
  'iron': 'Ferro',
  'magnesium': 'Magnesio',
  'potassium': 'Potassio',
  'zinc': 'Zinco',
  'vitamin-c': 'Vitamina C',
};

String macrosLine(num? protein, num? carbs, num? fat) =>
    'P ${amountText(protein)} · C ${amountText(carbs)} · G ${amountText(fat)}';

const _weekdays = ['Lun', 'Mar', 'Mer', 'Gio', 'Ven', 'Sab', 'Dom'];
const _months = ['gen', 'feb', 'mar', 'apr', 'mag', 'giu', 'lug', 'ago', 'set', 'ott', 'nov', 'dic'];

String mealName(String key) => mealNames[key] ?? 'Pasto';

String dayLabel(String iso) {
  final date = DateTime.tryParse(iso);
  if (date == null) return iso;
  return '${_weekdays[date.weekday - 1]} ${date.day} ${_months[date.month - 1]}';
}

String amountText(num? value) {
  if (value == null) return '0';
  final rounded = value.roundToDouble();
  if ((value - rounded).abs() < 0.05) return rounded.toInt().toString();
  return value.toStringAsFixed(1).replaceAll('.', ',');
}

String euroText(num? value) {
  final amount = value ?? 0;
  return '${amount.toStringAsFixed(2).replaceAll('.', ',')} €';
}

String gramsText(num? value) {
  final amount = value ?? 0;
  if (amount >= 1000) return '${amountText(amount / 1000)} kg';
  return '${amountText(amount)} g';
}

String mlText(num? value) {
  final amount = value ?? 0;
  if (amount >= 1000) return '${amountText(amount / 1000)} L';
  return '${amountText(amount)} ml';
}

double ratio(num? value, num? goal) {
  if (value == null || goal == null || goal <= 0) return 0;
  return (value / goal).clamp(0, 1).toDouble();
}

Map<String, dynamic> macrosOf(dynamic entry) {
  final macros = (entry is Map ? entry['macros'] : null) as Map<String, dynamic>?;
  return macros ?? <String, dynamic>{};
}

num kcalOf(dynamic entry) => (macrosOf(entry)['kcal'] as num?) ?? 0;
