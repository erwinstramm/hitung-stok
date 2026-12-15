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
    this.modelError,
    this.cached,
  });

  final LocalCount local;
  final CountPath path;
  final int visibleCount;
  final int modelCalls;
  final String hashHex;
  final bool cloudConfigured;
  final String? modelError;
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
    bool preferModel = false,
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
    var path = decision.path;
    var visible = decision.cached?.visibleCount ?? local.count;
    var calls = 0;
    String? modelError;
    final ask = shouldAskModel(
      path: path,
      preferModel: preferModel,
      configured: cloud.isConfigured,
      hasImage: jpegBytes != null,
    );
    if (ask && jpegBytes != null) {
      final counted = await cloud.countVisible(
        jpegBytes: jpegBytes,
        skuName: sku.name,
        shapeLabel: sku.shape.label,
        pile: mode == CountMode.pile,
      );
      if (counted.ok) {
        visible = counted.visible!;
        calls = 1;
        path = CountPath.model;
      } else {
        modelError = counted.error;
      }
    }
    return PipelineResult(
      local: local,
      path: path,
      visibleCount: visible,
      modelCalls: calls,
      hashHex: hashHex,
      cloudConfigured: cloud.isConfigured,
      modelError: modelError,
      cached: decision.cached,
    );
  }
}

bool shouldAskModel({
  required CountPath path,
  required bool preferModel,
  required bool configured,
  required bool hasImage,
}) {
  if (!configured || !hasImage || path == CountPath.cache) return false;
  if (preferModel) return true;
  return path == CountPath.model;
}
