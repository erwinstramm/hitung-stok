import 'dart:typed_data';

import 'package:image/image.dart' as im;

import '../models/enums.dart';
import '../models/sku.dart';
import 'frame_hash.dart';
import 'gray_image.dart';
import 'local_counter.dart';

class GrayFrameRequest {
  const GrayFrameRequest({
    required this.pixels,
    required this.width,
    required this.height,
    required this.shapeName,
    required this.minFraction,
    required this.maxFraction,
  });

  final Uint8List pixels;
  final int width;
  final int height;
  final String shapeName;
  final double minFraction;
  final double maxFraction;
}

class GrayFrameResult {
  const GrayFrameResult({
    required this.count,
    required this.confidence,
    required this.giantBlob,
    required this.shapeMostlyOk,
    required this.splitDelta,
    required this.boxValues,
    required this.sharpness,
    required this.hashHex,
    required this.previewPixels,
    required this.previewWidth,
    required this.previewHeight,
  });

  final int count;
  final double confidence;
  final bool giantBlob;
  final bool shapeMostlyOk;
  final double splitDelta;
  final List<double> boxValues;
  final double sharpness;
  final String hashHex;
  final Uint8List previewPixels;
  final int previewWidth;
  final int previewHeight;

  LocalCount toLocal() {
    final boxes = <NormBox>[];
    for (var i = 0; i + 3 < boxValues.length; i += 4) {
      boxes.add(
        NormBox(
          left: boxValues[i],
          top: boxValues[i + 1],
          width: boxValues[i + 2],
          height: boxValues[i + 3],
        ),
      );
    }
    return LocalCount(
      count: count,
      confidence: confidence,
      giantBlob: giantBlob,
      shapeMostlyOk: shapeMostlyOk,
      splitDelta: splitDelta,
      boxes: boxes,
    );
  }
}

class EncodedFrameRequest {
  const EncodedFrameRequest({
    required this.bytes,
    required this.shapeName,
    required this.minFraction,
    required this.maxFraction,
  });

  final Uint8List bytes;
  final String shapeName;
  final double minFraction;
  final double maxFraction;
}

class EncodedFrameResult {
  const EncodedFrameResult({
    required this.width,
    required this.height,
    required this.frame,
  });

  final int width;
  final int height;
  final GrayFrameResult frame;
}

GrayFrameResult countGrayFrame(GrayFrameRequest request) {
  final image = GrayImage(
    width: request.width,
    height: request.height,
    pixels: request.pixels,
  );
  return _countImage(
    image,
    _sku(request.shapeName, request.minFraction, request.maxFraction),
  );
}

EncodedFrameResult countEncodedFrame(EncodedFrameRequest request) {
  final decoded = im.decodeImage(request.bytes);
  if (decoded == null) {
    throw const FormatException('Foto tidak bisa dibaca.');
  }
  final oriented = im.bakeOrientation(decoded);
  final image = _fromPackage(oriented);
  final frame = _countImage(
    image,
    _sku(request.shapeName, request.minFraction, request.maxFraction),
  );
  return EncodedFrameResult(
    width: image.width,
    height: image.height,
    frame: frame,
  );
}

Sku _sku(String shapeName, double minFraction, double maxFraction) {
  return Sku(
    id: 'frame',
    name: 'frame',
    unit: 'pcs',
    shape: SkuShape.parse(shapeName),
    threshold: 0.85,
    minFraction: minFraction,
    maxFraction: maxFraction,
  );
}

GrayFrameResult _countImage(GrayImage image, Sku sku) {
  final local = const LocalCounter().count(image, sku);
  final preview = downscaleMaxWidth(image, 160);
  final boxes = <double>[];
  for (final box in local.boxes) {
    boxes.add(box.left);
    boxes.add(box.top);
    boxes.add(box.width);
    boxes.add(box.height);
  }
  return GrayFrameResult(
    count: local.count,
    confidence: local.confidence,
    giantBlob: local.giantBlob,
    shapeMostlyOk: local.shapeMostlyOk,
    splitDelta: local.splitDelta,
    boxValues: boxes,
    sharpness: sharpnessOf(preview),
    hashHex: averageHashHex(preview),
    previewPixels: preview.pixels,
    previewWidth: preview.width,
    previewHeight: preview.height,
  );
}

GrayImage _fromPackage(im.Image source) {
  final pixels = Uint8List(source.width * source.height);
  for (var y = 0; y < source.height; y++) {
    final row = y * source.width;
    for (var x = 0; x < source.width; x++) {
      final pixel = source.getPixel(x, y);
      final red = pixel.r.toInt();
      final green = pixel.g.toInt();
      final blue = pixel.b.toInt();
      pixels[row + x] = (red * 299 + green * 587 + blue * 114) ~/ 1000;
    }
  }
  return GrayImage(width: source.width, height: source.height, pixels: pixels);
}
