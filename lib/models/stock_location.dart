class StockLocation {
  const StockLocation({
    required this.id,
    required this.name,
    required this.zone,
  });

  final String id;
  final String name;
  final String zone;

  Map<String, Object> toJson() => {
        'id': id,
        'name': name,
        'zone': zone,
      };

  factory StockLocation.fromJson(Map<String, dynamic> json) {
    return StockLocation(
      id: json['id'] as String,
      name: json['name'] as String,
      zone: json['zone'] as String,
    );
  }
}
