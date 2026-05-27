import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/lot.dart';
import '../models/book_slot.dart';
import '../models/denomination_config.dart';
import '../services/storage_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  StorageService? _storage;
  List<DenominationConfig> _denoms = [];
  List<Lot> _lots = [];
  List<BookSlot> _slots = [];
  bool _loading = true;

  // Denomination book-config controllers keyed by price
  final Map<double, TextEditingController> _lengthCtrl = {};
  final Map<double, TextEditingController> _startCtrl  = {};

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    _storage ??= await StorageService.getInstance();
    final denoms = _storage!.getDenominations();
    final lots   = _storage!.getLots();
    final slots  = _storage!.getBookSlots();

    for (final d in denoms) {
      _lengthCtrl[d.price] =
          TextEditingController(text: d.bookLength.toString());
      _startCtrl[d.price] =
          TextEditingController(text: d.startingNumber.toString());
    }

    setState(() {
      _denoms  = denoms;
      _lots    = lots;
      _slots   = slots;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    for (final c in _lengthCtrl.values) c.dispose();
    for (final c in _startCtrl.values)  c.dispose();
    super.dispose();
  }

  Future<void> _saveAll() async {
    // Save denomination book configs
    for (final d in _denoms) {
      d.bookLength     = int.tryParse(_lengthCtrl[d.price]!.text) ?? d.bookLength;
      d.startingNumber = int.tryParse(_startCtrl[d.price]!.text)  ?? d.startingNumber;
    }
    await _storage!.saveDenominations(_denoms);

    // Save book slot assignments
    await _storage!.saveBookSlots(_slots);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Settings saved!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    }
  }

  // ── Denomination color ─────────────────────────────────────────────────────

  Color _denomColor(double price) {
    switch (price.toInt()) {
      case 1:  return const Color(0xFF2196F3);
      case 2:  return const Color(0xFF4CAF50);
      case 5:  return const Color(0xFFFF9800);
      case 10: return const Color(0xFF9C27B0);
      case 20: return const Color(0xFFE91E63);
      case 30: return const Color(0xFF00BCD4);
      case 50: return const Color(0xFF795548);
      default: return Colors.grey;
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Settings',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: cs.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(icon: Icon(Icons.style_rounded), text: 'Denominations'),
            Tab(icon: Icon(Icons.grid_view_rounded), text: 'Books'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saveAll,
            child: const Text('Save',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16)),
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // ── Tab 1: Denomination book configs ──────────────────────────────
          _DenomTab(
            denoms: _denoms,
            lengthCtrl: _lengthCtrl,
            startCtrl: _startCtrl,
            denomColor: _denomColor,
          ),

          // ── Tab 2: Book slot assignment ───────────────────────────────────
          _BooksTab(
            lots: _lots,
            slots: _slots,
            denoms: _denoms,
            denomColor: _denomColor,
            onSlotChanged: (slotId, price) {
              setState(() {
                final idx = _slots.indexWhere((s) => s.id == slotId);
                if (idx >= 0) _slots[idx].denominationPrice = price;
              });
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saveAll,
        backgroundColor: cs.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.save_rounded),
        label: const Text('Save All',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }
}

// ── Denomination Tab ──────────────────────────────────────────────────────────

class _DenomTab extends StatelessWidget {
  final List<DenominationConfig> denoms;
  final Map<double, TextEditingController> lengthCtrl;
  final Map<double, TextEditingController> startCtrl;
  final Color Function(double) denomColor;

  const _DenomTab({
    required this.denoms,
    required this.lengthCtrl,
    required this.startCtrl,
    required this.denomColor,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.blue.shade100),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline_rounded,
                  color: Colors.blue.shade600, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Set how many tickets are in each denomination\'s book and the starting serial number.\n\nExample: length=40, start=0 → tickets #0 through #39.',
                  style: TextStyle(color: Colors.blue.shade700, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        ...denoms.map((d) => _DenomCard(
              config: d,
              color: denomColor(d.price),
              lengthController: lengthCtrl[d.price]!,
              startController: startCtrl[d.price]!,
            )),
        const SizedBox(height: 80),
      ],
    );
  }
}

class _DenomCard extends StatelessWidget {
  final DenominationConfig config;
  final Color color;
  final TextEditingController lengthController;
  final TextEditingController startController;

  const _DenomCard({
    required this.config,
    required this.color,
    required this.lengthController,
    required this.startController,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withOpacity(0.4)),
              ),
              child: Center(
                child: Text(config.priceLabel,
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 16)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Book length',
                      style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 4),
                  TextFormField(
                    controller: lengthController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      suffixText: 'tickets',
                      suffixStyle:
                          TextStyle(color: Colors.grey.shade400, fontSize: 11),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 90,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Starts at',
                      style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 4),
                  TextFormField(
                    controller: startController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      hintText: '0',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 10),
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
}

// ── Books Tab ─────────────────────────────────────────────────────────────────

class _BooksTab extends StatelessWidget {
  final List<Lot> lots;
  final List<BookSlot> slots;
  final List<DenominationConfig> denoms;
  final Color Function(double) denomColor;
  final void Function(String slotId, double? price) onSlotChanged;

  const _BooksTab({
    required this.lots,
    required this.slots,
    required this.denoms,
    required this.denomColor,
    required this.onSlotChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.amber.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline_rounded,
                  color: Colors.amber.shade700, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Assign a denomination to each book slot. Slots set to "None" won\'t appear in the daily entry.',
                  style: TextStyle(color: Colors.amber.shade800, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        ...lots.map((lot) {
          final lotSlots = slots
              .where((s) => s.lotId == lot.id)
              .toList()
            ..sort((a, b) => a.bookNumber.compareTo(b.bookNumber));
          final activeCount = lotSlots.where((s) => s.isActive).length;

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
            child: Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                title: Row(
                  children: [
                    Text(lot.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$activeCount/${lot.bookCount} active',
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 11),
                      ),
                    ),
                  ],
                ),
                tilePadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                childrenPadding: EdgeInsets.zero,
                children: [
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ...lotSlots.map((slot) => _BookSlotRow(
                        slot: slot,
                        denoms: denoms,
                        denomColor: denomColor,
                        onChanged: (price) => onSlotChanged(slot.id, price),
                      )),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 80),
      ],
    );
  }
}

class _BookSlotRow extends StatelessWidget {
  final BookSlot slot;
  final List<DenominationConfig> denoms;
  final Color Function(double) denomColor;
  final void Function(double?) onChanged;

  const _BookSlotRow({
    required this.slot,
    required this.denoms,
    required this.denomColor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final color = slot.isActive ? denomColor(slot.denominationPrice!) : Colors.grey.shade300;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          // Book number badge
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: slot.isActive
                  ? color.withOpacity(0.15)
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: slot.isActive
                      ? color.withOpacity(0.4)
                      : Colors.grey.shade200),
            ),
            child: Center(
              child: Text(
                '${slot.bookNumber}',
                style: TextStyle(
                  color: slot.isActive ? color : Colors.grey.shade400,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Denomination dropdown
          Expanded(
            child: DropdownButtonFormField<double?>(
              value: slot.denominationPrice,
              isDense: true,
              decoration: InputDecoration(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                filled: slot.isActive,
                fillColor: slot.isActive ? color.withOpacity(0.05) : null,
              ),
              hint: Text('None',
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
              items: [
                const DropdownMenuItem<double?>(
                  value: null,
                  child: Text('None'),
                ),
                ...denoms.map((d) => DropdownMenuItem<double?>(
                      value: d.price,
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: denomColor(d.price),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(d.priceLabel,
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: denomColor(d.price),
                                  fontSize: 13)),
                        ],
                      ),
                    )),
              ],
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
