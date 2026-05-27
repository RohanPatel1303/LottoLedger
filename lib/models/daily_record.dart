class DailyRecord {
  final String id;
  final String bookSlotId;   // 'lot1_7' — which slot this record is for
  final String lotId;        // denormalized for easy queries
  final int bookNumber;      // denormalized for display
  final String date;         // 'yyyy-MM-dd'
  final int openingNumber;
  final int closingNumber;
  final double ticketPrice;     // snapshot at entry time
  final int bookLength;         // snapshot at entry time
  final int bookStartNumber;    // starting serial # of the denomination's book
  final int? newBookStartNumber; // overridden start # if a new book was loaded

  DailyRecord({
    required this.id,
    required this.bookSlotId,
    required this.lotId,
    required this.bookNumber,
    required this.date,
    required this.openingNumber,
    required this.closingNumber,
    required this.ticketPrice,
    required this.bookLength,
    required this.bookStartNumber,
    this.newBookStartNumber,
  });

  /// True when the book was sold out and a new one loaded during the day.
  bool get hasWraparound => closingNumber < openingNumber;

  /// Tickets sold today.
  ///
  /// No wraparound:  closing − opening
  ///
  /// Wraparound:     tickets to finish old book  +  tickets sold from new book
  ///   = (maxOldBook − opening)  +  (closing − newBookStart)
  int get ticketsSold {
    if (!hasWraparound) return closingNumber - openingNumber;

    final maxOldBook = bookStartNumber + bookLength - 1;
    final soldFromOld = (maxOldBook - openingNumber) + 1;
    final newStart = newBookStartNumber ?? bookStartNumber;
    final soldFromNew = closingNumber - newStart;
    return soldFromOld + soldFromNew;
  }

  double get salesAmount => ticketsSold * ticketPrice;

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookSlotId': bookSlotId,
        'lotId': lotId,
        'bookNumber': bookNumber,
        'date': date,
        'openingNumber': openingNumber,
        'closingNumber': closingNumber,
        'ticketPrice': ticketPrice,
        'bookLength': bookLength,
        'bookStartNumber': bookStartNumber,
        'newBookStartNumber': newBookStartNumber,
      };

  factory DailyRecord.fromJson(Map<String, dynamic> json) => DailyRecord(
        id: json['id'] as String,
        bookSlotId: json['bookSlotId'] as String? ??
            '${json['lotId']}_1', // migration fallback
        lotId: json['lotId'] as String,
        bookNumber: (json['bookNumber'] as num?)?.toInt() ?? 1,
        date: json['date'] as String,
        openingNumber: json['openingNumber'] as int,
        closingNumber: json['closingNumber'] as int,
        ticketPrice: (json['ticketPrice'] as num).toDouble(),
        bookLength: (json['bookLength'] as num?)?.toInt() ?? 40,
        bookStartNumber: (json['bookStartNumber'] as num?)?.toInt() ?? 0,
        newBookStartNumber: json['newBookStartNumber'] != null
            ? (json['newBookStartNumber'] as num).toInt()
            : null,
      );
}
