import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lot.dart';
import '../models/book_slot.dart';
import '../models/daily_record.dart';
import '../models/denomination_config.dart';

class StorageService {
  static const String _lotsKey    = 'lots_v3';
  static const String _booksKey   = 'book_slots_v1';
  static const String _recordsKey = 'records_v3';
  static const String _denomsKey  = 'denominations_v2';

  static StorageService? _instance;
  late SharedPreferences _prefs;

  StorageService._();

  static Future<StorageService> getInstance() async {
    if (_instance == null) {
      _instance = StorageService._();
      await _instance!._init();
    }
    return _instance!;
  }

  Future<void> _init() async {
    _prefs = await SharedPreferences.getInstance();

    // Seed defaults if first run
    if (_prefs.getString(_lotsKey) == null) {
      await saveLots(Lot.defaultLots());
    }
    if (_prefs.getString(_denomsKey) == null) {
      await saveDenominations(DenominationConfig.defaults());
    }
    if (_prefs.getString(_booksKey) == null) {
      final lots = getLots();
      final slots = lots
          .expand((lot) => BookSlot.defaultSlotsForLot(lot))
          .toList();
      await saveBookSlots(slots);
    }
  }

  // ── Lots ─────────────────────────────────────────────────────────────────

  List<Lot> getLots() {
    final data = _prefs.getString(_lotsKey);
    if (data == null) return Lot.defaultLots();
    return (jsonDecode(data) as List)
        .map((e) => Lot.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveLots(List<Lot> lots) async =>
      _prefs.setString(_lotsKey, jsonEncode(lots.map((l) => l.toJson()).toList()));

  // ── Book Slots ────────────────────────────────────────────────────────────

  List<BookSlot> getBookSlots() {
    final data = _prefs.getString(_booksKey);
    if (data == null) return [];
    return (jsonDecode(data) as List)
        .map((e) => BookSlot.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  List<BookSlot> getBookSlotsForLot(String lotId) =>
      getBookSlots().where((s) => s.lotId == lotId).toList()
        ..sort((a, b) => a.bookNumber.compareTo(b.bookNumber));

  List<BookSlot> getActiveBookSlots() =>
      getBookSlots().where((s) => s.isActive).toList();

  List<BookSlot> getActiveBookSlotsForLot(String lotId) =>
      getBookSlotsForLot(lotId).where((s) => s.isActive).toList();

  Future<void> saveBookSlots(List<BookSlot> slots) async =>
      _prefs.setString(_booksKey, jsonEncode(slots.map((s) => s.toJson()).toList()));

  Future<void> updateBookSlot(BookSlot updated) async {
    final slots = getBookSlots();
    final idx = slots.indexWhere((s) => s.id == updated.id);
    if (idx >= 0) slots[idx] = updated;
    await saveBookSlots(slots);
  }

  // ── Denomination Configs ──────────────────────────────────────────────────

  List<DenominationConfig> getDenominations() {
    final data = _prefs.getString(_denomsKey);
    if (data == null) return DenominationConfig.defaults();
    return (jsonDecode(data) as List)
        .map((e) => DenominationConfig.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  DenominationConfig? getDenominationByPrice(double price) {
    try {
      return getDenominations().firstWhere((d) => d.price == price);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveDenominations(List<DenominationConfig> configs) async =>
      _prefs.setString(
          _denomsKey, jsonEncode(configs.map((c) => c.toJson()).toList()));

  // ── Daily Records ─────────────────────────────────────────────────────────

  List<DailyRecord> getAllRecords() {
    final data = _prefs.getString(_recordsKey);
    if (data == null) return [];
    return (jsonDecode(data) as List)
        .map((e) => DailyRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> _saveAllRecords(List<DailyRecord> records) async =>
      _prefs.setString(
          _recordsKey, jsonEncode(records.map((r) => r.toJson()).toList()));

  Future<void> addOrUpdateRecord(DailyRecord record) async {
    final records = getAllRecords();
    final idx = records.indexWhere((r) => r.id == record.id);
    if (idx >= 0) {
      records[idx] = record;
    } else {
      records.add(record);
    }
    await _saveAllRecords(records);
  }

  List<DailyRecord> getRecordsForDate(String date) =>
      getAllRecords().where((r) => r.date == date).toList();

  List<DailyRecord> getRecordsForLotAndDate(String lotId, String date) =>
      getAllRecords()
          .where((r) => r.lotId == lotId && r.date == date)
          .toList();

  /// Most recent record for a specific book slot strictly before [beforeDate].
  DailyRecord? getLastRecordForBookSlot(String bookSlotId,
      {String? beforeDate}) {
    final records = getAllRecords()
        .where((r) => r.bookSlotId == bookSlotId)
        .where((r) => beforeDate == null || r.date.compareTo(beforeDate) < 0)
        .toList();
    if (records.isEmpty) return null;
    records.sort((a, b) => b.date.compareTo(a.date));
    return records.first;
  }

  /// All unique dates with records, sorted newest-first.
  List<String> getAllDates() {
    final dates = getAllRecords().map((r) => r.date).toSet().toList();
    dates.sort((a, b) => b.compareTo(a));
    return dates;
  }
}
