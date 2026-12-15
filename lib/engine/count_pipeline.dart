import 'dart:typed_data';

import '../models/count_session.dart';
import '../models/enums.dart';
import '../models/sku.dart';
import 'cloud_count_client.dart';
import 'count_router.dart';
import 'local_counter.dart';

class PipelineResult {
  const PipelineResult({
    required this.local,
    required this.path,
    required this.visibleCount,
    required this.modelCalls,
    required this.hashHex,
    required this.cloudConfigured,
    this.cached,
  });

  final LocalCount local;
  final CountPath path;
  final int visibleCount;
  final int modelCalls;
  final String hashHex;
  final bool cloudConfigured;
  final CountSession? cached;

  bool get showBoxes {
    if (local.boxes.isEmpty) return false;
    if (path == CountPath.model && modelCalls > 0) return false;
    final stored = cached;
    if (path == CountPath.cache &&
        stored != null &&
        stored.visibleCount != local.count) {
      return false;
    }
    return true;
  }
}

class CountPipeline {
  const CountPipeline(this.cloud);

  final CloudCountClient cloud;

  Future<PipelineResult> run({
    required LocalCount local,
    required String hashHex,
    required Sku sku,
    required CountMode mode,
    required bool stable,
    required List<CountSession> recent,
    required String locationId,
    Uint8List? jpegBytes,
    DateTime? now,
  }) async {
    final decision = decideRoute(
      local: local,
      sku: sku,
      mode: mode,
      stable: stable,
      hashHex: hashHex,
      locationId: locationId,
      recent: recent,
      now: now,
    );
    var visible = decision.cached?.visibleCount ?? local.count;
    var calls = 0;
    if (decision.path == CountPath.model &&
        cloud.isConfigured &&
        jpegBytes != null) {
      final counted = await cloud.countVisible(
        jpegBytes: jpegBytes,
        skuName: sku.name,
        shapeLabel: sku.shape.label,
      );
      if (counted != null) {
        visible = counted;
        calls = 1;
      }
    }
    return PipelineResult(
      local: local,
      path: decision.path,
      visibleCount: visible,
      modelCalls: calls,
      hashHex: hashHex,
      cloudConfigured: cloud.isConfigured,
      cached: decision.cached,
    );
  }
}
