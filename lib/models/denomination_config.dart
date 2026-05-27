/// Denomination = ticket price + how its books are structured.
/// Book range: startingNumber to (startingNumber + bookLength - 1).
/// Default: length=40, start=0 → tickets #0 through #39.
class DenominationConfig {
  final double price;
  int bookLength;
  int startingNumber;

  DenominationConfig({
    required this.price,
    required this.bookLength,
    required this.startingNumber,
  });

  /// Highest valid serial number in a book.
  int get maxNumber => startingNumber + bookLength - 1;

  String get priceLabel =>
      '\$${price % 1 == 0 ? price.toInt() : price}';

  Map<String, dynamic> toJson() => {
        'price': price,
        'bookLength': bookLength,
        'startingNumber': startingNumber,
      };

  factory DenominationConfig.fromJson(Map<String, dynamic> json) =>
      DenominationConfig(
        price: (json['price'] as num).toDouble(),
        bookLength: (json['bookLength'] as num?)?.toInt() ?? 40,
        startingNumber: (json['startingNumber'] as num?)?.toInt() ?? 0,
      );

  /// Sensible defaults — user can change in Settings.
  static List<DenominationConfig> defaults() => [
        DenominationConfig(price: 1.0,  bookLength: 40, startingNumber: 0),
        DenominationConfig(price: 2.0,  bookLength: 40, startingNumber: 0),
        DenominationConfig(price: 5.0,  bookLength: 40, startingNumber: 0),
        DenominationConfig(price: 10.0, bookLength: 30, startingNumber: 0),
        DenominationConfig(price: 20.0, bookLength: 30, startingNumber: 0),
        DenominationConfig(price: 30.0, bookLength: 20, startingNumber: 0),
        DenominationConfig(price: 50.0, bookLength: 20, startingNumber: 0),
      ];

  static const List<double> allPrices = [1, 2, 5, 10, 20, 30, 50];
}
