import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/count_session.dart';
import '../models/enums.dart';
import '../models/sku.dart';
import '../models/stock_location.dart';

class StockSnapshot {
  const StockSnapshot({
    required this.activeLocationId,
    required this.locations,
    required this.skus,
    required this.sessions,
  });

  final String activeLocationId;
  final List<StockLocation> locations;
  final List<Sku> skus;
  final List<CountSession> sessions;

  factory StockSnapshot.seed() {
    return const StockSnapshot(
      activeLocationId: 'gudang-a',
      locations: [
        StockLocation(id: 'gudang-a', name: 'Gudang A', zone: 'Zona kering'),
        StockLocation(id: 'gudang-b', name: 'Gudang B', zone: 'Zona basah'),
      ],
      skus: [
        Sku(
          id: 'botol-600',
          name: 'Botol 600 ml',
          unit: 'pcs',
          shape: SkuShape.round,
          threshold: 0.85,
        ),
        Sku(
          id: 'kaleng-cat',
          name: 'Kaleng cat 1 kg',
          unit: 'pcs',
          shape: SkuShape.cylinder,
          threshold: 0.85,
        ),
        Sku(
          id: 'dus-mie',
          name: 'Dus mie',
          unit: 'pcs',
          shape: SkuShape.box,
          threshold: 0.70,
          maxFraction: 0.35,
        ),
        Sku(
          id: 'jerigen',
          name: 'Jerigen 5 L',
          unit: 'pcs',
          shape: SkuShape.free,
          threshold: 0.90,
        ),
      ],
      sessions: [],
    );
  }

  StockSnapshot copyWith({
    String? activeLocationId,
    List<StockLocation>? locations,
    List<Sku>? skus,
    List<CountSession>? sessions,
  }) {
    return StockSnapshot(
      activeLocationId: activeLocationId ?? this.activeLocationId,
      locations: locations ?? this.locations,
      skus: skus ?? this.skus,
      sessions: sessions ?? this.sessions,
    );
  }

  Map<String, Object> toJson() => {
        'version': 1,
        'activeLocationId': activeLocationId,
        'locations': locations.map((item) => item.toJson()).toList(),
        'skus': skus.map((item) => item.toJson()).toList(),
        'sessions': sessions.map((item) => item.toJson()).toList(),
      };

  factory StockSnapshot.fromJson(Map<String, dynamic> json) {
    return StockSnapshot(
      activeLocationId: json['activeLocationId'] as String,
      locations: [
        for (final item in json['locations'] as List<dynamic>)
          StockLocation.fromJson(item as Map<String, dynamic>),
      ],
      skus: [
        for (final item in json['skus'] as List<dynamic>)
          Sku.fromJson(item as Map<String, dynamic>),
      ],
      sessions: [
        for (final item in json['sessions'] as List<dynamic>)
          CountSession.fromJson(item as Map<String, dynamic>),
      ],
    );
  }
}

abstract class StockRepository {
  Future<StockSnapshot> load();

  Future<void> save(StockSnapshot snapshot);
}

class MemoryStockRepository implements StockRepository {
  MemoryStockRepository(this.snapshot);

  StockSnapshot snapshot;

  @override
  Future<StockSnapshot> load() async => snapshot;

  @override
  Future<void> save(StockSnapshot snapshot) async {
    this.snapshot = snapshot;
  }
}

class PrefsStockRepository implements StockRepository {
  static const storageKey = 'hitung_stok.v1';

  @override
  Future<StockSnapshot> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return StockSnapshot.seed();
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return StockSnapshot.seed();
      return StockSnapshot.fromJson(json);
    } on FormatException {
      return StockSnapshot.seed();
    } on TypeError {
      return StockSnapshot.seed();
    }
  }

  @override
  Future<void> save(StockSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(snapshot.toJson()));
  }
}
