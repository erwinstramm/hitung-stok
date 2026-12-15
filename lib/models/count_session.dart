import 'enums.dart';

class CountSession {
  const CountSession({
    required this.id,
    required this.skuId,
    required this.skuName,
    required this.unit,
    required this.locationId,
    required this.locationName,
    required this.mode,
    required this.visibleCount,
    required this.layers,
    required this.correctedCount,
    required this.path,
    required this.modelCalls,
    required this.confidence,
    required this.imageHash,
    required this.createdAt,
    this.imagePath,
    this.note = '',
  });

  final String id;
  final String skuId;
  final String skuName;
  final String unit;
  final String locationId;
  final String locationName;
  final CountMode mode;
  final int visibleCount;
  final int layers;
  final int correctedCount;
  final CountPath path;
  final int modelCalls;
  final double confidence;
  final String imageHash;
  final DateTime createdAt;
  final String? imagePath;
  final String note;

  Map<String, Object?> toJson() => {
        'id': id,
        'skuId': skuId,
        'skuName': skuName,
        'unit': unit,
        'locationId': locationId,
        'locationName': locationName,
        'mode': mode.name,
        'visibleCount': visibleCount,
        'layers': layers,
        'correctedCount': correctedCount,
        'path': path.name,
        'modelCalls': modelCalls,
        'confidence': confidence,
        'imageHash': imageHash,
        'createdAt': createdAt.toIso8601String(),
        'imagePath': imagePath,
        'note': note,
      };

  factory CountSession.fromJson(Map<String, dynamic> json) {
    return CountSession(
      id: json['id'] as String,
      skuId: json['skuId'] as String,
      skuName: json['skuName'] as String,
      unit: json['unit'] as String,
      locationId: json['locationId'] as String,
      locationName: json['locationName'] as String,
      mode: CountMode.parse(json['mode'] as String),
      visibleCount: json['visibleCount'] as int,
      layers: json['layers'] as int,
      correctedCount: json['correctedCount'] as int,
      path: CountPath.parse(json['path'] as String),
      modelCalls: json['modelCalls'] as int,
      confidence: (json['confidence'] as num).toDouble(),
      imageHash: json['imageHash'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      imagePath: json['imagePath'] as String?,
      note: json['note'] as String? ?? '',
    );
  }
}
