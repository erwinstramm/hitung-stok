import 'enums.dart';

class Sku {
  const Sku({
    required this.id,
    required this.name,
    required this.unit,
    required this.shape,
    required this.threshold,
    this.minFraction = 0.002,
    this.maxFraction = 0.18,
  });

  final String id;
  final String name;
  final String unit;
  final SkuShape shape;

  /// Keyakinan minimum agar hitungan lokal boleh disimpan tanpa model.
  final double threshold;

  /// Luas blob terkecil, sebagai pecahan luas frame.
  final double minFraction;

  /// Di atas pecahan ini, satu gumpalan dianggap tumpukan.
  final double maxFraction;

  Sku copyWith({
    String? name,
    String? unit,
    SkuShape? shape,
    double? threshold,
    double? minFraction,
    double? maxFraction,
  }) {
    return Sku(
      id: id,
      name: name ?? this.name,
      unit: unit ?? this.unit,
      shape: shape ?? this.shape,
      threshold: threshold ?? this.threshold,
      minFraction: minFraction ?? this.minFraction,
      maxFraction: maxFraction ?? this.maxFraction,
    );
  }

  Map<String, Object> toJson() => {
        'id': id,
        'name': name,
        'unit': unit,
        'shape': shape.name,
        'threshold': threshold,
        'minFraction': minFraction,
        'maxFraction': maxFraction,
      };

  factory Sku.fromJson(Map<String, dynamic> json) {
    return Sku(
      id: json['id'] as String,
      name: json['name'] as String,
      unit: json['unit'] as String,
      shape: SkuShape.parse(json['shape'] as String),
      threshold: (json['threshold'] as num).toDouble(),
      minFraction: (json['minFraction'] as num?)?.toDouble() ?? 0.002,
      maxFraction: (json['maxFraction'] as num?)?.toDouble() ?? 0.18,
    );
  }
}
