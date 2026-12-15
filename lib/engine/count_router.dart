import '../models/count_session.dart';
import '../models/enums.dart';
import '../models/sku.dart';
import 'frame_hash.dart';
import 'local_counter.dart';

class RouteDecision {
  const RouteDecision(this.path, {this.cached});

  final CountPath path;
  final CountSession? cached;
}

const cacheWindow = Duration(minutes: 10);
const cacheHamming = 5;

RouteDecision decideRoute({
  required LocalCount local,
  required Sku sku,
  required CountMode mode,
  required bool stable,
  required String hashHex,
  required String locationId,
  required List<CountSession> recent,
  DateTime? now,
}) {
  final cached = matchCachedSession(
    hashHex: hashHex,
    skuId: sku.id,
    locationId: locationId,
    recent: recent,
    now: now ?? DateTime.now(),
  );
  if (cached != null) {
    return RouteDecision(CountPath.cache, cached: cached);
  }
  if (local.count == 0) {
    return const RouteDecision(CountPath.review);
  }
  if (mode == CountMode.pile || local.giantBlob || !local.shapeMostlyOk) {
    return const RouteDecision(CountPath.model);
  }
  if (stable && local.confidence >= sku.threshold) {
    return const RouteDecision(CountPath.local);
  }
  if (local.splitDelta <= 0.10 && local.confidence >= 0.5) {
    return const RouteDecision(CountPath.review);
  }
  return const RouteDecision(CountPath.model);
}

CountSession? matchCachedSession({
  required String hashHex,
  required String skuId,
  required String locationId,
  required List<CountSession> recent,
  required DateTime now,
}) {
  final ordered = [...recent]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  for (final session in ordered) {
    if (session.skuId != skuId || session.locationId != locationId) continue;
    if (now.difference(session.createdAt) > cacheWindow) continue;
    if (hammingHex(hashHex, session.imageHash) <= cacheHamming) {
      return session;
    }
  }
  return null;
}
