import 'package:flutter/foundation.dart';

import '../data/stock_repository.dart';
import '../models/count_session.dart';
import '../models/sku.dart';
import '../models/stock_location.dart';

class StockController extends ChangeNotifier {
  StockController(this._repository);

  final StockRepository _repository;
  StockSnapshot? _snapshot;
  bool loading = true;

  bool get ready => _snapshot != null;

  List<StockLocation> get locations => List.unmodifiable(_snapshot!.locations);

  List<Sku> get skus => List.unmodifiable(_snapshot!.skus);

  List<CountSession> get sessions {
    final items = [..._snapshot!.sessions];
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  StockLocation get activeLocation {
    final id = _snapshot!.activeLocationId;
    return locations.firstWhere(
      (item) => item.id == id,
      orElse: () => locations.first,
    );
  }

  List<CountSession> get recentSessions {
    return sessions
        .where((item) => item.locationId == activeLocation.id)
        .take(8)
        .toList();
  }

  Iterable<CountSession> get _todayHere {
    return sessions.where(
      (item) =>
          item.locationId == activeLocation.id && _isToday(item.createdAt),
    );
  }

  int get todayTotal =>
      _todayHere.fold(0, (sum, item) => sum + item.correctedCount);

  int get todaySessionCount => _todayHere.length;

  String get todayUnit {
    final units = _todayHere.map((item) => item.unit).toSet();
    if (units.length == 1) return units.single;
    if (units.isEmpty) return 'pcs';
    return 'satuan';
  }

  Future<void> init() async {
    try {
      _snapshot = await _repository.load();
    } on FormatException {
      _snapshot = StockSnapshot.seed();
    } on TypeError {
      _snapshot = StockSnapshot.seed();
    }
    loading = false;
    notifyListeners();
  }

  Future<void> setActiveLocation(String id) async {
    if (_snapshot == null || _snapshot!.activeLocationId == id) return;
    _snapshot = _snapshot!.copyWith(activeLocationId: id);
    notifyListeners();
    await _repository.save(_snapshot!);
  }

  Future<void> saveSession(CountSession session) async {
    final current = _snapshot;
    if (current == null) return;
    _snapshot = current.copyWith(sessions: [session, ...current.sessions]);
    notifyListeners();
    await _repository.save(_snapshot!);
  }

  Future<void> upsertSku(Sku sku) async {
    final current = _snapshot;
    if (current == null) return;
    final next = [...current.skus];
    final index = next.indexWhere((item) => item.id == sku.id);
    if (index >= 0) {
      next[index] = sku;
    } else {
      next.add(sku);
    }
    _snapshot = current.copyWith(skus: next);
    notifyListeners();
    await _repository.save(_snapshot!);
  }
}

bool _isToday(DateTime value) {
  final local = value.toLocal();
  final now = DateTime.now();
  return local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
}
