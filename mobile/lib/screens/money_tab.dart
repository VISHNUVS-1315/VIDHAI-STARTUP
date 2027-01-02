import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/money.dart';
import 'forms.dart';

Widget _card(Widget child) =>
    Card(color: Colors.white.withAlpha(242), child: child);

/// Totals and record list for one farm.
List<Widget> moneyTab({
  required List<Entry> entries,
  required void Function(String kind) onAdd,
  required void Function(Entry) onEdit,
  required void Function(Entry) onRemove,
}) {
  final s = Summary(entries);
  Widget row(String key, String value, {Color? color}) => ListTile(
        dense: true,
        title: Text(tr(key)),
        trailing: Text(value,
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w700, color: color)),
      );
  return [
    _card(Column(children: [
      row('spent', rupees(s.spent)),
      row('revenue', rupees(s.revenue)),
      row(s.net < 0 ? 'loss' : 'profit', rupees(s.net.abs()),
          color: s.net < 0 ? Colors.red.shade800 : primaryGreen),
      row('pending', rupees(s.pending)),
      if (s.costPerKg != null) row('cost_per_kg', rupees(s.costPerKg!)),
    ])),
    if (s.byCategory.isNotEmpty)
      _card(Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final c in s.byCategory.entries) ...[
              Text('${tr(c.key)}  ${rupees(c.value)}'),
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 10),
                child: LinearProgressIndicator(
                    value: c.value / s.spent, minHeight: 8, color: earth),
              ),
            ],
          ],
        ),
      )),
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final kind in entryKinds)
          FilledButton.icon(
              onPressed: () => onAdd(kind),
              icon: const Icon(Icons.add),
              label: Text(tr(kind))),
      ]),
    ),
    if (entries.isEmpty) _card(ListTile(title: Text(tr('no_records')))),
    for (final e in entries)
      _card(ListTile(
        onTap: () => onEdit(e),
        title: Text([
          tr(e.kind),
          if (e.category.isNotEmpty) tr(e.category),
          if (e.crop.isNotEmpty) tr(e.crop),
        ].join(' · ')),
        subtitle: Text([
          e.date,
          if (e.amount != null) rupees(e.amount!),
          if (e.quantity != null)
            '${formatFixed(e.quantity!, 3)} ${tr(e.unit)}',
          if (e.note.isNotEmpty) e.note,
        ].join(' · ')),
        trailing: IconButton(
          tooltip: tr('remove'),
          icon: const Icon(Icons.delete_outline),
          onPressed: () => onRemove(e),
        ),
      )),
  ];
}

/// Returns the saved entry through Navigator.pop.
class EntryForm extends StatefulWidget {
  const EntryForm(
      {super.key, required this.farm, required this.kind, this.entry});
  final Farm farm;
  final String kind;
  final Entry? entry;

  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  final _form = GlobalKey<FormState>();
  late final e = widget.entry;
  // one id per form, so saving twice cannot create two records
  late final _id = e?.id ?? newId();
  late var _date = e?.date ?? dateOnly(DateTime.now());
  late var _category = e?.category.isNotEmpty == true ? e!.category : 'seeds';
  late var _crop = e?.crop ??
      (widget.farm.crops.isEmpty ? '' : widget.farm.crops.first);
  late var _unit = e?.unit ?? 'kg';
  late final _amount = _number(e?.amount, 2);
  late final _received = _number(e?.received, 2);
  late final _quantity = _number(e?.quantity, 3);
  late final _note = TextEditingController(text: e?.note);

  TextEditingController _number(int? v, int scale) =>
      TextEditingController(text: v == null ? '' : formatFixed(v, scale));

  @override
  void dispose() {
    for (final c in [_amount, _received, _quantity, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _input(TextEditingController c, String key, int scale,
          {bool required = true, int? Function()? max}) =>
      gap(TextFormField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: tr(key)),
        validator: (v) {
          if ((v ?? '').trim().isEmpty) {
            return required ? tr('required') : null;
          }
          final n = parseFixed(v, scale);
          final limit = max?.call();
          if (n == null || (required && n == 0)) return tr('bad_area');
          if (limit != null && n > limit) return tr('too_much');
          return null;
        },
      ));

  void _save() {
    if (!_form.currentState!.validate()) return;
    final kind = widget.kind;
    Navigator.pop(
      context,
      Entry(
        id: _id,
        farmId: widget.farm.id,
        kind: kind,
        date: _date,
        crop: _crop,
        category: kind == 'expense' ? _category : '',
        amount: kind == 'harvest' ? null : parseFixed(_amount.text, 2),
        received: kind == 'sale' ? parseFixed(_received.text, 2) : null,
        quantity: kind == 'expense' ? null : parseFixed(_quantity.text, 3),
        unit: _unit,
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    return Scaffold(
      appBar: AppBar(title: Text(tr(kind))),
      body: Form(
        key: _form,
        child: Card(
          margin: const EdgeInsets.all(12),
          color: Colors.white.withAlpha(225),
          child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (kind == 'expense')
                choice('category', expenseCategories, _category,
                    (v) => _category = v),
              choice('crop', {'', ...widget.farm.crops, ...cropKeys, _crop}.toList(), _crop,
                  (v) => _crop = v),
              if (kind != 'expense') ...[
                _input(_quantity, 'quantity', 3),
                choice('unit', quantityUnits, _unit, (v) => _unit = v),
              ],
              if (kind != 'harvest')
                _input(_amount, kind == 'sale' ? 'sale_total' : 'amount', 2),
              if (kind == 'sale')
                _input(_received, 'received', 2,
                    required: false,
                    max: () => parseFixed(_amount.text, 2)),
              gap(OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text(_date),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: DateTime.parse(_date),
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (d != null && mounted) {
                    setState(() => _date = dateOnly(d));
                  }
                },
              )),
              field(_note, 'note'),
              FilledButton(onPressed: _save, child: Text(tr('save'))),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
