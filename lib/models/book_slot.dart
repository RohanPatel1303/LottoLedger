import 'lot.dart';

/// A single numbered slot within a lot.
/// Lot 1 has slots 1–44, Lot 2 has 1–52, Lot 3 has 1–8.
/// Each slot holds one denomination of scratch-off tickets.
class BookSlot {
  final String id;         // '${lotId}_${bookNumber}'  e.g. 'lot1_7'
  final String lotId;
  final int bookNumber;    // 1-based
  double? denominationPrice; // null = not yet assigned

  BookSlot({
    required this.id,
    required this.lotId,
    required this.bookNumber,
    this.denominationPrice,
  });

  bool get isActive => denominationPrice != null;

  static String buildId(String lotId, int bookNumber) =>
      '${lotId}_$bookNumber';

  Map<String, dynamic> toJson() => {
        'id': id,
        'lotId': lotId,
        'bookNumber': bookNumber,
        'denominationPrice': denominationPrice,
      };

  factory BookSlot.fromJson(Map<String, dynamic> json) => BookSlot(
        id: json['id'] as String,
        lotId: json['lotId'] as String,
        bookNumber: json['bookNumber'] as int,
        denominationPrice: json['denominationPrice'] != null
            ? (json['denominationPrice'] as num).toDouble()
            : null,
      );

  /// Generate all empty slots for a lot.
  static List<BookSlot> defaultSlotsForLot(Lot lot) =>
      List.generate(
        lot.bookCount,
        (i) => BookSlot(
          id: buildId(lot.id, i + 1),
          lotId: lot.id,
          bookNumber: i + 1,
        ),
      );
}
