import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import '../models/enums.dart';
import '../models/sku.dart';
import 'gray_image.dart';

class NormBox {
  const NormBox({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final double left;
  final double top;
  final double width;
  final double height;
}

class LocalCount {
  const LocalCount({
    required this.count,
    required this.confidence,
    required this.giantBlob,
    required this.shapeMostlyOk,
    required this.splitDelta,
    required this.boxes,
  });

  final int count;
  final double confidence;
  final bool giantBlob;
  final bool shapeMostlyOk;
  final double splitDelta;
  final List<NormBox> boxes;

  static const empty = LocalCount(
    count: 0,
    confidence: 0.15,
    giantBlob: false,
    shapeMostlyOk: false,
    splitDelta: 0,
    boxes: [],
  );
}

class LocalCounter {
  const LocalCounter({this.maxProcessWidth = 160});

  final int maxProcessWidth;

  LocalCount count(GrayImage source, Sku sku) {
    final image = downscaleMaxWidth(source, maxProcessWidth);
    final width = image.width;
    final height = image.height;
    final pixels = image.pixels;
    final background = _borderMedian(pixels, width, height);
    final diff = Uint8List(pixels.length);
    for (var i = 0; i < pixels.length; i++) {
      diff[i] = (pixels[i] - background).abs();
    }
    final threshold = math.max(_otsu(diff), 24);
    final mask = Uint8List(diff.length);
    for (var i = 0; i < diff.length; i++) {
      if (diff[i] >= threshold) mask[i] = 1;
    }
    final opened = _open(mask, width, height);
    final components = _components(opened, width, height);
    final minArea = math.max(8, (sku.minFraction * width * height).round());
    final maxArea = sku.maxFraction * width * height;
    final kept = components.where((item) => item.area >= minArea).toList();
    if (kept.isEmpty) return LocalCount.empty;

    final giant = kept.any((item) => item.area > maxArea);
    var shapeOk = 0;
    final boxes = <NormBox>[];
    for (final item in kept) {
      if (_matchesShape(sku.shape, item)) shapeOk++;
      boxes.add(
        NormBox(
          left: item.minX / width,
          top: item.minY / height,
          width: (item.maxX - item.minX + 1) / width,
          height: (item.maxY - item.minY + 1) / height,
        ),
      );
    }
    final shapeMostlyOk = shapeOk / kept.length >= 0.6;
    final areas = kept.map((item) => item.area).toList();
    final split = _splitEstimate(areas);
    final splitDelta =
        split == 0 ? 0.0 : math.max(0, split - kept.length) / split;
    final confidence = _confidence(
      count: kept.length,
      giant: giant,
      shapeMostlyOk: shapeMostlyOk,
      splitDelta: splitDelta,
    );
    return LocalCount(
      count: kept.length,
      confidence: confidence,
      giantBlob: giant,
      shapeMostlyOk: shapeMostlyOk,
      splitDelta: splitDelta,
      boxes: boxes.length > 60 ? boxes.sublist(0, 60) : boxes,
    );
  }
}

double _confidence({
  required int count,
  required bool giant,
  required bool shapeMostlyOk,
  required double splitDelta,
}) {
  if (count == 0) return 0.15;
  if (giant) return 0.25;
  if (!shapeMostlyOk) return 0.35;
  if (splitDelta > 0.10) return 0.55;
  return 0.92;
}

int _splitEstimate(List<int> areas) {
  if (areas.isEmpty) return 0;
  if (areas.length == 1) return 1;
  final sorted = [...areas]..sort();
  final median = sorted[sorted.length ~/ 2];
  if (median <= 0) return areas.length;
  var total = 0;
  for (final area in areas) {
    total += (area / median).round().clamp(1, 8);
  }
  return total;
}

bool _matchesShape(SkuShape shape, _Component item) {
  final boxWidth = item.maxX - item.minX + 1;
  final boxHeight = item.maxY - item.minY + 1;
  final aspect = boxWidth / boxHeight;
  final circularity = item.perimeter <= 0
      ? 0.0
      : 4 * math.pi * item.area / (item.perimeter * item.perimeter);
  switch (shape) {
    case SkuShape.round:
    case SkuShape.cylinder:
      return circularity >= 0.45 && aspect >= 0.65 && aspect <= 1.55;
    case SkuShape.box:
      return aspect >= 0.35 && aspect <= 2.8;
    case SkuShape.free:
      return true;
  }
}

int _borderMedian(Uint8List pixels, int width, int height) {
  final samples = <int>[];
  for (var x = 0; x < width; x++) {
    samples.add(pixels[x]);
    samples.add(pixels[(height - 1) * width + x]);
  }
  for (var y = 1; y < height - 1; y++) {
    samples.add(pixels[y * width]);
    samples.add(pixels[y * width + width - 1]);
  }
  samples.sort();
  return samples[samples.length ~/ 2];
}

int _otsu(Uint8List values) {
  final hist = List<int>.filled(256, 0);
  for (final value in values) {
    hist[value]++;
  }
  final total = values.length;
  var sum = 0;
  for (var i = 0; i < 256; i++) {
    sum += i * hist[i];
  }
  var sumBackground = 0;
  var weightBackground = 0;
  var best = -1.0;
  var threshold = 0;
  for (var t = 0; t < 256; t++) {
    weightBackground += hist[t];
    if (weightBackground == 0) continue;
    final weightForeground = total - weightBackground;
    if (weightForeground == 0) break;
    sumBackground += t * hist[t];
    final meanBackground = sumBackground / weightBackground;
    final meanForeground = (sum - sumBackground) / weightForeground;
    final between = weightBackground *
        weightForeground *
        (meanBackground - meanForeground) *
        (meanBackground - meanForeground);
    if (between > best) {
      best = between;
      threshold = t;
    }
  }
  return threshold;
}

Uint8List _open(Uint8List mask, int width, int height) {
  final eroded = _erode4(mask, width, height);
  final opened = _dilate4(eroded, width, height);
  for (final value in opened) {
    if (value == 1) return opened;
  }
  return mask;
}

Uint8List _erode4(Uint8List mask, int width, int height) {
  final out = Uint8List(mask.length);
  for (var y = 1; y < height - 1; y++) {
    for (var x = 1; x < width - 1; x++) {
      final index = y * width + x;
      if (mask[index] == 0) continue;
      if (mask[index - 1] == 1 &&
          mask[index + 1] == 1 &&
          mask[index - width] == 1 &&
          mask[index + width] == 1) {
        out[index] = 1;
      }
    }
  }
  return out;
}

Uint8List _dilate4(Uint8List mask, int width, int height) {
  final out = Uint8List(mask.length);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final index = y * width + x;
      if (mask[index] == 0) continue;
      out[index] = 1;
      if (x > 0) out[index - 1] = 1;
      if (x + 1 < width) out[index + 1] = 1;
      if (y > 0) out[index - width] = 1;
      if (y + 1 < height) out[index + width] = 1;
    }
  }
  return out;
}

List<_Component> _components(Uint8List mask, int width, int height) {
  final seen = Uint8List(mask.length);
  final found = <_Component>[];
  for (var index = 0; index < mask.length; index++) {
    if (mask[index] == 0 || seen[index] == 1) continue;
    final component = _Component();
    _flood(index, mask, seen, width, height, component);
    found.add(component);
  }
  return found;
}

void _flood(
  int start,
  Uint8List mask,
  Uint8List seen,
  int width,
  int height,
  _Component component,
) {
  final queue = ListQueue<int>()..add(start);
  seen[start] = 1;
  while (queue.isNotEmpty) {
    final index = queue.removeFirst();
    final x = index % width;
    final y = index ~/ width;
    component.area++;
    if (x < component.minX) component.minX = x;
    if (y < component.minY) component.minY = y;
    if (x > component.maxX) component.maxX = x;
    if (y > component.maxY) component.maxY = y;
    _visitNeighbor(x - 1, y, mask, seen, width, height, queue, component);
    _visitNeighbor(x + 1, y, mask, seen, width, height, queue, component);
    _visitNeighbor(x, y - 1, mask, seen, width, height, queue, component);
    _visitNeighbor(x, y + 1, mask, seen, width, height, queue, component);
  }
}

void _visitNeighbor(
  int x,
  int y,
  Uint8List mask,
  Uint8List seen,
  int width,
  int height,
  ListQueue<int> queue,
  _Component component,
) {
  if (x < 0 || y < 0 || x >= width || y >= height || mask[y * width + x] == 0) {
    component.perimeter++;
    return;
  }
  final index = y * width + x;
  if (seen[index] == 1) return;
  seen[index] = 1;
  queue.add(index);
}

class _Component {
  int area = 0;
  int perimeter = 0;
  int minX = 1 << 30;
  int minY = 1 << 30;
  int maxX = 0;
  int maxY = 0;
}
