class Lot {
  final String id;
  String name;
  int bookCount; // total numbered book slots (44, 52, 8)

  Lot({
    required this.id,
    required this.name,
    required this.bookCount,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'bookCount': bookCount,
      };

  factory Lot.fromJson(Map<String, dynamic> json) => Lot(
        id: json['id'] as String,
        name: json['name'] as String,
        bookCount: (json['bookCount'] as num?)?.toInt() ??
            (json['id'] == 'lot1'
                ? 44
                : json['id'] == 'lot2'
                    ? 52
                    : 8),
      );

  static List<Lot> defaultLots() => [
        Lot(id: 'lot1', name: 'Lot 1', bookCount: 44),
        Lot(id: 'lot2', name: 'Lot 2', bookCount: 52),
        Lot(id: 'lot3', name: 'Lot 3', bookCount: 8),
      ];
}
