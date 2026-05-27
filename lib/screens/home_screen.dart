import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/lot.dart';
import '../models/book_slot.dart';
import '../models/daily_record.dart';
import '../services/storage_service.dart';
import 'daily_entry_screen.dart';
import 'settings_screen.dart';
import 'history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  StorageService? _storage;
  List<Lot> _lots = [];
  List<BookSlot> _activeSlots = [];
  List<DailyRecord> _todayRecords = [];
  bool _loading = true;

  String get _today => DateFormat('yyyy-MM-dd').format(DateTime.now());

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    _storage ??= await StorageService.getInstance();
    setState(() {
      _lots         = _storage!.getLots();
      _activeSlots  = _storage!.getActiveBookSlots();
      _todayRecords = _storage!.getRecordsForDate(_today);
      _loading      = false;
    });
  }

  bool get _hasAnyActive => _activeSlots.isNotEmpty;

  bool get _hasEnteredToday {
    if (_activeSlots.isEmpty) return false;
    return _activeSlots.every(
        (s) => _todayRecords.any((r) => r.bookSlotId == s.id));
  }

  double get _totalSales =>
      _todayRecords.fold(0.0, (s, r) => s + r.salesAmount);

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final cs = Theme.of(context).colorScheme;
    final enteredCount =
        _activeSlots.where((s) => _todayRecords.any((r) => r.bookSlotId == s.id)).length;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('LottoLedger',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: cs.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            tooltip: 'History',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HistoryScreen()),
            ).then((_) => _loadData()),
          ),
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            tooltip: 'Settings',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ).then((_) => _loadData()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Setup prompt
              if (!_hasAnyActive) _buildSetupBanner(context),

              // Today's summary card
              _buildTodayCard(context, cs),
              const SizedBox(height: 24),

              // Per-lot summaries
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Scratch-Off Lots',
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                  Text(
                    '$enteredCount/${_activeSlots.length} books entered',
                    style: TextStyle(
                        color: Colors.grey.shade500, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              ..._lots.map((lot) {
                final lotSlots = _activeSlots
                    .where((s) => s.lotId == lot.id)
                    .toList()
                  ..sort((a, b) => a.bookNumber.compareTo(b.bookNumber));
                final lotRecords = _todayRecords
                    .where((r) => r.lotId == lot.id)
                    .toList();
                return _LotSummaryCard(
                  lot: lot,
                  activeSlots: lotSlots,
                  records: lotRecords,
                );
              }),

              const SizedBox(height: 16),

              // Entry button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: !_hasAnyActive
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DailyEntryScreen(
                                lots: _lots,
                                activeSlots: _activeSlots,
                                existingRecords: _todayRecords,
                                storage: _storage!,
                                date: _today,
                              ),
                            ),
                          ).then((_) => _loadData()),
                  icon: Icon(_hasEnteredToday
                      ? Icons.edit_rounded
                      : Icons.add_rounded),
                  label: Text(_hasEnteredToday
                      ? 'Edit Today\'s Entry'
                      : 'Enter Today\'s Closing Numbers'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: cs.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 2,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSetupBanner(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SettingsScreen()),
      ).then((_) => _loadData()),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.orange.shade300),
        ),
        child: Row(
          children: [
            Icon(Icons.touch_app_rounded, color: Colors.orange.shade600),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Setup required',
                      style: TextStyle(
                          color: Colors.orange.shade800,
                          fontWeight: FontWeight.bold)),
                  Text(
                    'Tap to assign denominations to book slots in Settings → Books.',
                    style:
                        TextStyle(color: Colors.orange.shade700, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Colors.orange.shade600),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayCard(BuildContext context, ColorScheme cs) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [cs.primary, cs.primary.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: cs.primary.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(DateFormat('EEEE').format(DateTime.now()),
                  style: const TextStyle(color: Colors.white70, fontSize: 14)),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _hasEnteredToday
                      ? Colors.green.shade400
                      : Colors.orange.shade400,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _hasEnteredToday ? '✓ Complete' : 'Pending',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            DateFormat('MMMM d, yyyy').format(DateTime.now()),
            style: const TextStyle(
                color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 16),
          const Text('Total Sales Today',
              style: TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 4),
          Text(
            '\$${_totalSales.toStringAsFixed(2)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.bold,
              letterSpacing: -1,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Lot Summary Card ──────────────────────────────────────────────────────────

class _LotSummaryCard extends StatelessWidget {
  final Lot lot;
  final List<BookSlot> activeSlots;
  final List<DailyRecord> records;

  const _LotSummaryCard({
    required this.lot,
    required this.activeSlots,
    required this.records,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enteredCount =
        activeSlots.where((s) => records.any((r) => r.bookSlotId == s.id)).length;
    final totalSales = records.fold(0.0, (s, r) => s + r.salesAmount);
    final allEntered = activeSlots.isNotEmpty && enteredCount == activeSlots.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: allEntered
              ? cs.primary.withOpacity(0.3)
              : Colors.grey.shade200,
        ),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            // Badge
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: allEntered
                    ? cs.primary
                    : (activeSlots.isNotEmpty
                        ? cs.primary.withOpacity(0.1)
                        : Colors.grey.shade100),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(
                  lot.id.replaceAll('lot', ''),
                  style: TextStyle(
                    color: allEntered
                        ? Colors.white
                        : (activeSlots.isNotEmpty
                            ? cs.primary
                            : Colors.grey.shade400),
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(lot.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15)),
                  if (activeSlots.isEmpty)
                    Text('No books configured',
                        style: TextStyle(
                            color: Colors.orange.shade600, fontSize: 12))
                  else
                    Text(
                      '$enteredCount/${activeSlots.length} books entered  •  ${lot.bookCount} total slots',
                      style: TextStyle(
                          color: Colors.grey.shade500, fontSize: 12),
                    ),
                ],
              ),
            ),
            if (records.isNotEmpty)
              Text(
                '\$${totalSales.toStringAsFixed(2)}',
                style: TextStyle(
                  color: cs.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
