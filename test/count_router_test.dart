import 'package:flutter_test/flutter_test.dart';
import 'dart:typed_data';

import 'package:hitung_stok/engine/count_pipeline.dart';
import 'package:hitung_stok/engine/cloud_count_client.dart';
import 'package:hitung_stok/engine/count_router.dart';
import 'package:hitung_stok/engine/frame_hash.dart';
import 'package:hitung_stok/engine/gray_image.dart';
import 'package:hitung_stok/engine/local_counter.dart';
import 'package:hitung_stok/models/count_session.dart';
import 'package:hitung_stok/models/enums.dart';
import 'package:hitung_stok/models/sku.dart';

void main() {
  const counter = LocalCounter();
  const bottle = Sku(
    id: 'botol',
    name: 'Botol',
    unit: 'pcs',
    shape: SkuShape.round,
    threshold: 0.85,
  );
  const pipeline = CountPipeline(UnconfiguredCloudCountClient());
  final now = DateTime.utc(2026, 12, 14, 3);

  GrayImage squares() {
    final image = GrayImage.filled(60, 60, 255);
    image.fillRect(5, 5, 10, 10, 0);
    image.fillRect(25, 5, 10, 10, 0);
    image.fillRect(45, 5, 10, 10, 0);
    return image;
  }

  test('hitungan stabil yang yakin tetap lokal', () async {
    final image = squares();
    final local = counter.count(image, bottle);
    final result = await pipeline.run(
      local: local,
      hashHex: averageHashHex(image),
      sku: bottle,
      mode: CountMode.scattered,
      stable: true,
      recent: const [],
      locationId: 'gudang-a',
      now: now,
    );
    expect(result.path, CountPath.local);
    expect(result.modelCalls, 0);
    expect(result.visibleCount, 3);
  });

  test('frame yang belum stabil masuk koreksi, bukan model', () async {
    final image = squares();
    final local = counter.count(image, bottle);
    final result = await pipeline.run(
      local: local,
      hashHex: averageHashHex(image),
      sku: bottle,
      mode: CountMode.scattered,
      stable: false,
      recent: const [],
      locationId: 'gudang-a',
      now: now,
    );
    expect(result.path, CountPath.review);
    expect(result.modelCalls, 0);
  });

  test('tumpukan menandai perlu model tanpa memanggilnya', () async {
    final image = squares();
    final local = counter.count(image, bottle);
    final result = await pipeline.run(
      local: local,
      hashHex: averageHashHex(image),
      sku: bottle,
      mode: CountMode.pile,
      stable: true,
      recent: const [],
      locationId: 'gudang-a',
      now: now,
    );
    expect(result.path, CountPath.model);
    expect(result.cloudConfigured, isFalse);
    expect(result.modelCalls, 0);
    expect(result.visibleCount, 3);
  });

  test('gumpalan besar perlu model dan tetap 0 panggilan', () async {
    final image = GrayImage.filled(60, 60, 255)..fillRect(10, 10, 40, 40, 0);
    final local = counter.count(image, bottle);
    final result = await pipeline.run(
      local: local,
      hashHex: averageHashHex(image),
      sku: bottle,
      mode: CountMode.scattered,
      stable: true,
      recent: const [],
      locationId: 'gudang-a',
      now: now,
    );
    expect(local.giantBlob, isTrue);
    expect(result.path, CountPath.model);
    expect(result.modelCalls, 0);
  });

  test('hash yang sama dalam 10 menit memakai hasil tersimpan', () async {
    final image = squares();
    final hash = averageHashHex(image);
    final cached = CountSession(
      id: 'sesi-1',
      skuId: bottle.id,
      skuName: bottle.name,
      unit: bottle.unit,
      locationId: 'gudang-a',
      locationName: 'Gudang A',
      mode: CountMode.scattered,
      visibleCount: 3,
      layers: 1,
      correctedCount: 4,
      path: CountPath.local,
      modelCalls: 0,
      confidence: 0.92,
      imageHash: hash,
      createdAt: now.subtract(const Duration(minutes: 4)),
    );
    final decision = decideRoute(
      local: counter.count(image, bottle),
      sku: bottle,
      mode: CountMode.scattered,
      stable: true,
      hashHex: hash,
      locationId: 'gudang-a',
      recent: [cached],
      now: now,
    );
    expect(decision.path, CountPath.cache);
    expect(decision.cached?.correctedCount, 4);
  });

  test('mode akurat memanggil model sekali meski lokal yakin', () async {
    final image = squares();
    final local = counter.count(image, bottle);
    final cloud = _FakeCloud(11);
    final result = await CountPipeline(cloud).run(
      local: local,
      hashHex: averageHashHex(image),
      sku: bottle,
      mode: CountMode.scattered,
      stable: true,
      recent: const [],
      locationId: 'gudang-a',
      jpegBytes: Uint8List.fromList([1, 2, 3]),
      preferModel: true,
      now: now,
    );
    expect(cloud.calls, 1);
    expect(result.path, CountPath.model);
    expect(result.visibleCount, 11);
    expect(result.modelCalls, 1);
  });
}

class _FakeCloud implements CloudCountClient {
  _FakeCloud(this.value);

  final int value;
  int calls = 0;

  @override
  bool get isConfigured => true;

  @override
  Future<CloudCountResult> countVisible({
    required Uint8List jpegBytes,
    required String skuName,
    required String shapeLabel,
    required bool pile,
  }) async {
    calls++;
    return CloudCountResult(visible: value);
  }
}
