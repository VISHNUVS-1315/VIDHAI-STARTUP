// Money is counted in paise and quantity in grams/thousandths, never in doubles.

const entryKinds = ['expense', 'harvest', 'sale'];
const expenseCategories = [
  'seeds', 'fertilizer', 'pesticide', 'organic_input', 'labour', 'machinery', //
  'water', 'electricity', 'diesel', 'lease', 'maintenance', 'harvesting',
  'transport', 'packaging', 'other',
];
const quantityUnits = ['kg', 'quintal', 'tonne', 'bag', 'piece'];

/// kg per unit. Bags and pieces have no fixed weight.
const _kg = {'kg': 1, 'quintal': 100, 'tonne': 1000};

/// "1500.5" with scale 2 -> 150050. Null when not a valid positive number.
int? parseFixed(String? text, int scale) {
  final m = RegExp(r'^(\d{1,9})(?:\.(\d*))?$').firstMatch((text ?? '').trim());
  if (m == null) return null;
  final frac = m.group(2) ?? '';
  if (frac.length > scale) return null;
  return int.parse('${m.group(1)}${frac.padRight(scale, '0')}');
}

String formatFixed(int value, int scale) {
  final sign = value < 0 ? '-' : '';
  final s = value.abs().toString().padLeft(scale + 1, '0');
  return '$sign${s.substring(0, s.length - scale)}.${s.substring(s.length - scale)}';
}

String rupees(int paise) => '₹${formatFixed(paise, 2)}';

class Entry {
  const Entry({
    required this.id,
    required this.farmId,
    required this.kind,
    required this.date,
    this.crop = '',
    this.category = '',
    this.amount,
    this.received,
    this.quantity,
    this.unit = 'kg',
    this.note = '',
  });

  final String id, farmId, kind, date, crop, category, unit, note;
  final int? amount, received; // paise
  final int? quantity; // thousandths of [unit]

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        id: j['id'] as String,
        farmId: j['farm_id'] as String,
        kind: j['kind'] as String,
        date: j['entry_date'] as String,
        crop: j['crop'] as String,
        category: j['category'] as String,
        amount: parseFixed(j['amount'] as String?, 2),
        received: parseFixed(j['received'] as String?, 2),
        quantity: parseFixed(j['quantity'] as String?, 3),
        unit: j['unit'] as String,
        note: j['note'] as String,
      );

  /// API body. The id goes in the URL.
  Map<String, dynamic> toJson() => {
        'farm_id': farmId,
        'kind': kind,
        'entry_date': date,
        'crop': crop,
        'category': category,
        'amount': amount == null ? null : formatFixed(amount!, 2),
        'received': received == null ? null : formatFixed(received!, 2),
        'quantity': quantity == null ? null : formatFixed(quantity!, 3),
        'unit': unit,
        'note': note,
      };
}

class Summary {
  Summary(Iterable<Entry> entries) {
    var grams = 0;
    var otherUnit = false;
    for (final e in entries) {
      switch (e.kind) {
        case 'expense':
          spent += e.amount!;
          byCategory[e.category] = (byCategory[e.category] ?? 0) + e.amount!;
        case 'sale':
          revenue += e.amount!;
          pending += e.amount! - (e.received ?? 0);
        case 'harvest':
          final kg = _kg[e.unit];
          if (kg == null) {
            otherUnit = true;
          } else {
            grams += e.quantity! * kg;
          }
      }
    }
    // only when every harvest has a known weight
    if (grams > 0 && !otherUnit) costPerKg = (spent * 1000 / grams).round();
  }

  int spent = 0, revenue = 0, pending = 0;
  int? costPerKg; // paise
  final byCategory = <String, int>{};

  /// Recorded sales minus recorded expenses. Unsold produce is not counted.
  int get net => revenue - spent;
}
