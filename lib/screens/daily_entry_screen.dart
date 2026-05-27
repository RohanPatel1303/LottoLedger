import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/lot.dart';
import '../models/book_slot.dart';
import '../models/daily_record.dart';
import '../models/denomination_config.dart';
import '../services/storage_service.dart';

class DailyEntryScreen extends StatefulWidget {
  final List<Lot> lots;
  final List<BookSlot> activeSlots; // only slots with a denomination assigned
  final List<DailyRecord> existingRecords;
  final StorageService storage;
  final String date;

  const DailyEntryScreen({
    super.key,
    required this.lots,
    required this.activeSlots,
    required this.existingRecords,
    required this.storage,
    required this.date,
  });

  @override
  State<DailyEntryScreen> createState() => _DailyEntryScreenState();
}

class _DailyEntryScreenState extends State<DailyEntryScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers keyed by bookSlotId
  late Map<String, TextEditingController> _openingCtrl;
  late Map<String, TextEditingController> _closingCtrl;
  late Map<String, TextEditingController> _newBookStartCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _openingCtrl      = {};
    _closingCtrl      = {};
    _newBookStartCtrl = {};

    for (final slot in widget.activeSlots) {
      final denom =
          widget.storage.getDenominationByPrice(slot.denominationPrice!);
      if (denom == null) continue;

      final existing = widget.existingRecords
          .where((r) => r.bookSlotId == slot.id)
          .toList();

      int opening;
      int? closing;
      int? newBookStart;

      if (existing.isNotEmpty) {
        opening      = existing.first.openingNumber;
        closing      = existing.first.closingNumber;
        newBookStart = existing.first.newBookStartNumber;
      } else {
        final last = widget.storage
            .getLastRecordForBookSlot(slot.id, beforeDate: widget.date);
        opening = last?.closingNumber ?? denom.startingNumber;
      }

      _openingCtrl[slot.id] =
          TextEditingController(text: opening.toString());
      _closingCtrl[slot.id] =
          TextEditingController(text: closing?.toString() ?? '');
      _newBookStartCtrl[slot.id] = TextEditingController(
          text: (newBookStart ?? denom.startingNumber).toString());
    }
  }

  @override
  void dispose() {
    for (final c in _openingCtrl.values)      c.dispose();
    for (final c in _closingCtrl.values)      c.dispose();
    for (final c in _newBookStartCtrl.values) c.dispose();
    super.dispose();
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  bool _isWraparound(String slotId) {
    final o = int.tryParse(_openingCtrl[slotId]?.text ?? '');
    final c = int.tryParse(_closingCtrl[slotId]?.text ?? '');
    return o != null && c != null && c < o;
  }

  int _calcSold(BookSlot slot, DenominationConfig denom) {
    final o = int.tryParse(_openingCtrl[slot.id]?.text ?? '') ?? 0;
    final c = int.tryParse(_closingCtrl[slot.id]?.text ?? '');
    if (c == null) return 0;
    if (c >= o) return c - o;
    final newStart = int.tryParse(_newBookStartCtrl[slot.id]?.text ?? '') ??
        denom.startingNumber;
    return (denom.maxNumber - o + 1) + (c - newStart);
  }

  double _calcSales(BookSlot slot, DenominationConfig denom) =>
      _calcSold(slot, denom) * denom.price;

  double get _previewTotal => widget.activeSlots.fold(0.0, (sum, slot) {
        final denom =
            widget.storage.getDenominationByPrice(slot.denominationPrice!);
        if (denom == null) return sum;
        return sum + _calcSales(slot, denom);
      });

  // ── Save ──────────────────────────────────────────────────────────────────

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    const uuid = Uuid();

    for (final slot in widget.activeSlots) {
      final denom =
          widget.storage.getDenominationByPrice(slot.denominationPrice!);
      if (denom == null) continue;
      if (_closingCtrl[slot.id]?.text.isEmpty ?? true) continue;

      final opening    = int.parse(_openingCtrl[slot.id]!.text);
      final closing    = int.parse(_closingCtrl[slot.id]!.text);
      final wraparound = closing < opening;
      final newBookStart = wraparound
          ? int.tryParse(_newBookStartCtrl[slot.id]?.text ?? '') ??
              denom.startingNumber
          : null;

      final existing = widget.existingRecords
          .where((r) => r.bookSlotId == slot.id)
          .toList();

      await widget.storage.addOrUpdateRecord(DailyRecord(
        id: existing.isNotEmpty ? existing.first.id : uuid.v4(),
        bookSlotId:     slot.id,
        lotId:          slot.lotId,
        bookNumber:     slot.bookNumber,
        date:           widget.date,
        openingNumber:  opening,
        closingNumber:  closing,
        ticketPrice:    denom.price,
        bookLength:     denom.bookLength,
        bookStartNumber: denom.startingNumber,
        newBookStartNumber: newBookStart,
      ));
    }

    if (mounted) {
      setState(() => _saving = false);
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Report saved!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dateLabel = DateFormat('MMMM d, yyyy')
        .format(DateFormat('yyyy-MM-dd').parse(widget.date));

    // Group active slots by lot (preserving lot order)
    final slotsByLot = <Lot, List<BookSlot>>{};
    for (final lot in widget.lots) {
      final lotSlots = widget.activeSlots
          .where((s) => s.lotId == lot.id)
          .toList()
        ..sort((a, b) => a.bookNumber.compareTo(b.bookNumber));
      if (lotSlots.isNotEmpty) slotsByLot[lot] = lotSlots;
    }

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: Text('Entry – $dateLabel',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: cs.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: widget.activeSlots.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.settings_rounded,
                      size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text('No book slots configured',
                      style: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 16,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Text('Go to Settings → Books to assign\ndenominations to slots.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.grey.shade400, fontSize: 13)),
                ],
              ),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Auto-fill banner
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.blue.shade100),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.auto_awesome_rounded,
                            color: Colors.blue.shade600, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Opening numbers are auto-filled from yesterday\'s closing. Adjust if needed.',
                            style: TextStyle(
                                color: Colors.blue.shade700, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Lot groups
                  ...slotsByLot.entries.map((entry) {
                    final lot   = entry.key;
                    final slots = entry.value;
                    return _LotGroup(
                      lot: lot,
                      slots: slots,
                      storage: widget.storage,
                      openingCtrl: _openingCtrl,
                      closingCtrl: _closingCtrl,
                      newBookStartCtrl: _newBookStartCtrl,
                      isWraparound: _isWraparound,
                      calcSold: _calcSold,
                      calcSales: _calcSales,
                      onChanged: () => setState(() {}),
                    );
                  }),

                  // Grand total
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 16),
                    decoration: BoxDecoration(
                      color: cs.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cs.primary.withOpacity(0.2)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Sales',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)),
                        Text(
                          '\$${_previewTotal.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 24,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: cs.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: _saving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            )
                          : const Text('Save Report',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
    );
  }
}

// ── Lot Group ─────────────────────────────────────────────────────────────────

class _LotGroup extends StatelessWidget {
  final Lot lot;
  final List<BookSlot> slots;
  final StorageService storage;
  final Map<String, TextEditingController> openingCtrl;
  final Map<String, TextEditingController> closingCtrl;
  final Map<String, TextEditingController> newBookStartCtrl;
  final bool Function(String) isWraparound;
  final int Function(BookSlot, DenominationConfig) calcSold;
  final double Function(BookSlot, DenominationConfig) calcSales;
  final VoidCallback onChanged;

  const _LotGroup({
    required this.lot,
    required this.slots,
    required this.storage,
    required this.openingCtrl,
    required this.closingCtrl,
    required this.newBookStartCtrl,
    required this.isWraparound,
    required this.calcSold,
    required this.calcSales,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Lot header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(lot.name,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 16)),
          ),
          const Divider(height: 1),

          // Book slot rows
          ...slots.asMap().entries.map((entry) {
            final i    = entry.key;
            final slot = entry.value;
            final denom =
                storage.getDenominationByPrice(slot.denominationPrice!);
            if (denom == null) return const SizedBox.shrink();

            return Column(
              children: [
                if (i > 0)
                  const Divider(height: 1, indent: 16, endIndent: 16),
                _BookSlotEntry(
                  slot: slot,
                  denom: denom,
                  openingCtrl:      openingCtrl[slot.id]!,
                  closingCtrl:      closingCtrl[slot.id]!,
                  newBookStartCtrl: newBookStartCtrl[slot.id]!,
                  isWraparound:     isWraparound(slot.id),
                  sold:             calcSold(slot, denom),
                  sales:            calcSales(slot, denom),
                  onChanged:        onChanged,
                ),
              ],
            );
          }),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ── Individual Book Slot Entry ────────────────────────────────────────────────

class _BookSlotEntry extends StatelessWidget {
  final BookSlot slot;
  final DenominationConfig denom;
  final TextEditingController openingCtrl;
  final TextEditingController closingCtrl;
  final TextEditingController newBookStartCtrl;
  final bool isWraparound;
  final int sold;
  final double sales;
  final VoidCallback onChanged;

  const _BookSlotEntry({
    required this.slot,
    required this.denom,
    required this.openingCtrl,
    required this.closingCtrl,
    required this.newBookStartCtrl,
    required this.isWraparound,
    required this.sold,
    required this.sales,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs    = Theme.of(context).colorScheme;
    final range = '${denom.startingNumber}–${denom.maxNumber}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Book # + denomination + range
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: cs.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text('${slot.bookNumber}',
                      style: TextStyle(
                          color: cs.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14)),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cs.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(denom.priceLabel,
                    style: TextStyle(
                        color: cs.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13)),
              ),
              const SizedBox(width: 8),
              Text('tickets $range',
                  style: TextStyle(
                      color: Colors.grey.shade500, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 10),

          // Opening / Closing fields
          Row(
            children: [
              _NumberField(
                label: 'Opening #',
                hint: range,
                controller: openingCtrl,
                onChanged: onChanged,
                isAutoFilled: true,
                validator: (v) => _validateRange(v, denom),
              ),
              Padding(
                padding:
                    const EdgeInsets.only(top: 20, left: 8, right: 8),
                child: Icon(Icons.arrow_forward_rounded,
                    color: Colors.grey.shade400),
              ),
              _NumberField(
                label: 'Closing #',
                hint: range,
                controller: closingCtrl,
                onChanged: onChanged,
                validator: (v) =>
                    v == null || v.isEmpty ? null : _validateRange(v, denom),
              ),
            ],
          ),

          // Wraparound banner
          if (isWraparound) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.replay_rounded,
                          size: 16, color: Colors.amber.shade700),
                      const SizedBox(width: 6),
                      Text('New book loaded today',
                          style: TextStyle(
                              color: Colors.amber.shade800,
                              fontWeight: FontWeight.bold,
                              fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('New book starts at',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w500)),
                            const SizedBox(height: 4),
                            TextFormField(
                              controller: newBookStartCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              onChanged: (_) => onChanged(),
                              decoration: InputDecoration(
                                hintText: denom.startingNumber.toString(),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                                contentPadding:
                                    const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 10),
                                filled: true,
                                fillColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Old book ended at',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade500)),
                              const SizedBox(height: 2),
                              Text('#${denom.maxNumber}',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                      color: Colors.amber.shade700)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 10),

          // Preview
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('$sold tickets sold',
                    style: TextStyle(
                        color: Colors.grey.shade700, fontSize: 13)),
                Text('\$${sales.toStringAsFixed(2)}',
                    style: TextStyle(
                        color: cs.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 16)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _validateRange(String? v, DenominationConfig d) {
    if (v == null || v.isEmpty) return 'Required';
    final n = int.tryParse(v);
    if (n == null) return 'Invalid';
    if (n < d.startingNumber || n > d.maxNumber) {
      return '${d.startingNumber}–${d.maxNumber}';
    }
    return null;
  }
}

class _NumberField extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final bool isAutoFilled;
  final String? Function(String?) validator;

  const _NumberField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.onChanged,
    required this.validator,
    this.isAutoFilled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600)),
              if (isAutoFilled) ...[
                const SizedBox(width: 4),
                Tooltip(
                  message: 'Auto-filled from yesterday\'s closing',
                  child: Icon(Icons.auto_awesome_rounded,
                      size: 12, color: Colors.blue.shade400),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle:
                  TextStyle(fontSize: 11, color: Colors.grey.shade400),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10)),
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 12),
              filled: isAutoFilled,
              fillColor: isAutoFilled ? Colors.blue.shade50 : null,
            ),
            validator: validator,
          ),
        ],
      ),
    );
  }
}
