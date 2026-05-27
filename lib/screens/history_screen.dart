import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/lot.dart';
import '../models/daily_record.dart';
import '../services/storage_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  StorageService? _storage;
  List<Lot> _lots = [];
  List<String> _dates = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    _storage ??= await StorageService.getInstance();
    setState(() {
      _lots   = _storage!.getLots();
      _dates  = _storage!.getAllDates();
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Sales History',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: cs.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _dates.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long_rounded,
                      size: 72, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text('No records yet',
                      style: TextStyle(
                          color: Colors.grey.shade400,
                          fontSize: 18,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Text(
                    'Enter your first daily closing numbers\nto get started.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.grey.shade400, fontSize: 14),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _dates.length + 1,
              itemBuilder: (ctx, i) {
                if (i == 0) return _buildSummaryBanner();
                final date    = _dates[i - 1];
                final records = _storage!.getRecordsForDate(date);
                return _DayCard(
                  date: date,
                  records: records,
                  lots: _lots,
                );
              },
            ),
    );
  }

  Widget _buildSummaryBanner() {
    if (_dates.isEmpty) return const SizedBox.shrink();
    final all        = _storage!.getAllRecords();
    final grandTotal = all.fold(0.0, (s, r) => s + r.salesAmount);
    final avgPerDay  = _dates.isEmpty ? 0.0 : grandTotal / _dates.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary,
            Theme.of(context).colorScheme.primary.withOpacity(0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SummaryTile(
                label: 'All-Time Sales',
                value: '\$${grandTotal.toStringAsFixed(2)}'),
          ),
          Container(width: 1, height: 40, color: Colors.white24),
          Expanded(
            child: _SummaryTile(
                label: 'Avg / Day',
                value: '\$${avgPerDay.toStringAsFixed(2)}'),
          ),
          Container(width: 1, height: 40, color: Colors.white24),
          Expanded(
            child: _SummaryTile(
                label: 'Days Recorded', value: '${_dates.length}'),
          ),
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;
  const _SummaryTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      );
}

// ── Day Card ──────────────────────────────────────────────────────────────────

class _DayCard extends StatelessWidget {
  final String date;
  final List<DailyRecord> records;
  final List<Lot> lots;

  const _DayCard({
    required this.date,
    required this.records,
    required this.lots,
  });

  @override
  Widget build(BuildContext context) {
    final cs         = Theme.of(context).colorScheme;
    final parsedDate = DateFormat('yyyy-MM-dd').parse(date);
    final isToday    = date == DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dayTotal   = records.fold(0.0, (s, r) => s + r.salesAmount);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border:
            isToday ? Border.all(color: cs.primary, width: 1.5) : null,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          title: Row(
            children: [
              if (isToday)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text('Today',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold)),
                ),
              Expanded(
                child: Text(
                  DateFormat('EEE, MMM d, yyyy').format(parsedDate),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ],
          ),
          trailing: Text(
            '\$${dayTotal.toStringAsFixed(2)}',
            style: TextStyle(
              color: cs.primary,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          children: [
            const Divider(height: 1, indent: 16, endIndent: 16),
            // Group records by lot
            ...lots.expand((lot) {
              final lotRecords =
                  records.where((r) => r.lotId == lot.id).toList()
                    ..sort((a, b) => a.bookNumber.compareTo(b.bookNumber));
              if (lotRecords.isEmpty) return <Widget>[];

              final lotTotal =
                  lotRecords.fold(0.0, (s, r) => s + r.salesAmount);

              return [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Row(
                    children: [
                      Text(lot.name,
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: cs.primary)),
                      const Spacer(),
                      Text('\$${lotTotal.toStringAsFixed(2)}',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: cs.primary)),
                    ],
                  ),
                ),
                ...lotRecords.map((rec) => Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
                      child: Row(
                        children: [
                          // Book # badge
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: cs.primary.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Center(
                              child: Text('${rec.bookNumber}',
                                  style: TextStyle(
                                      color: cs.primary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Denomination badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: cs.primary.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              '\$${rec.ticketPrice.toInt()}',
                              style: TextStyle(
                                  color: cs.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${rec.openingNumber} → ${rec.closingNumber}  •  ${rec.ticketsSold} sold',
                              style: TextStyle(
                                  color: Colors.grey.shade600, fontSize: 12),
                            ),
                          ),
                          if (rec.hasWraparound)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Icon(Icons.replay_rounded,
                                  size: 14, color: Colors.amber.shade700),
                            ),
                          Text(
                            '\$${rec.salesAmount.toStringAsFixed(2)}',
                            style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    )),
                const SizedBox(height: 4),
              ];
            }),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
