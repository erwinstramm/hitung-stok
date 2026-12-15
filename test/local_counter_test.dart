import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitung_stok/engine/count_isolate.dart';
import 'package:hitung_stok/engine/frame_hash.dart';
import 'package:hitung_stok/engine/gray_image.dart';
import 'package:hitung_stok/engine/local_counter.dart';
import 'package:hitung_stok/models/enums.dart';
import 'package:hitung_stok/models/sku.dart';
import 'package:image/image.dart' as im;

void main() {
  const counter = LocalCounter();
  const bottle = Sku(
    id: 'botol',
    name: 'Botol',
    unit: 'pcs',
    shape: SkuShape.round,
    threshold: 0.85,
  );

  GrayImage squares() {
    final image = GrayImage.filled(60, 60, 255);
    image.fillRect(5, 5, 10, 10, 0);
    image.fillRect(25, 5, 10, 10, 0);
    image.fillRect(45, 5, 10, 10, 0);
    return image;
  }

  test('tiga kotak terpisah terhitung dengan keyakinan tinggi', () {
    final result = counter.count(squares(), bottle);
    expect(result.count, 3);
    expect(result.boxes, hasLength(3));
    expect(result.giantBlob, isFalse);
    expect(result.shapeMostlyOk, isTrue);
    expect(result.confidence, greaterThanOrEqualTo(0.85));
  });

  test('frame kosong tidak mengarang jumlah', () {
    final result = counter.count(GrayImage.filled(60, 60, 240), bottle);
    expect(result.count, 0);
    expect(result.confidence, lessThan(0.5));
  });

  test('satu gumpalan besar menurunkan keyakinan', () {
    final image = GrayImage.filled(60, 60, 255);
    image.fillRect(10, 10, 40, 40, 0);
    final result = counter.count(image, bottle);
    expect(result.count, 1);
    expect(result.giantBlob, isTrue);
    expect(result.confidence, lessThan(0.5));
  });

  test('hash sama untuk gambar yang sama', () {
    final image = squares();
    final hash = averageHashHex(image);
    expect(hammingHex(hash, hash), 0);
  });

  test('foto terdekode dihitung di isolate', () async {
    final source = im.Image(width: 60, height: 60);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        source.setPixelRgb(x, y, 255, 255, 255);
      }
    }
    for (final origin in [5, 25, 45]) {
      for (var y = 5; y < 15; y++) {
        for (var x = origin; x < origin + 10; x++) {
          source.setPixelRgb(x, y, 0, 0, 0);
        }
      }
    }
    final result = await compute(
      countEncodedFrame,
      EncodedFrameRequest(
        bytes: im.encodePng(source),
        shapeName: SkuShape.round.name,
        minFraction: bottle.minFraction,
        maxFraction: bottle.maxFraction,
      ),
    );
    expect(result.width, 60);
    expect(result.frame.count, 3);
    expect(result.frame.hashHex, isNotEmpty);
  });
}
