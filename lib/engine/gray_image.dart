import 'dart:typed_data';

class GrayImage {
  GrayImage({
    required this.width,
    required this.height,
    required this.pixels,
  }) : assert(pixels.length == width * height);

  final int width;
  final int height;
  final Uint8List pixels;

  factory GrayImage.filled(int width, int height, int value) {
    final pixels = Uint8List(width * height);
    if (value != 0) {
      pixels.fillRange(0, pixels.length, value);
    }
    return GrayImage(width: width, height: height, pixels: pixels);
  }

  void fillRect(int x, int y, int rectWidth, int rectHeight, int value) {
    final x1 = x.clamp(0, width);
    final y1 = y.clamp(0, height);
    final x2 = (x + rectWidth).clamp(0, width);
    final y2 = (y + rectHeight).clamp(0, height);
    for (var yy = y1; yy < y2; yy++) {
      final row = yy * width;
      for (var xx = x1; xx < x2; xx++) {
        pixels[row + xx] = value;
      }
    }
  }
}

GrayImage downscaleMaxWidth(GrayImage source, int maxWidth) {
  if (source.width <= maxWidth) return source;
  final width = maxWidth;
  final height =
      (source.height * maxWidth / source.width).round().clamp(1, 100000);
  final pixels = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    final sy0 = (y * source.height / height).floor();
    var sy1 = ((y + 1) * source.height / height).floor();
    if (sy1 <= sy0) sy1 = sy0 + 1;
    for (var x = 0; x < width; x++) {
      final sx0 = (x * source.width / width).floor();
      var sx1 = ((x + 1) * source.width / width).floor();
      if (sx1 <= sx0) sx1 = sx0 + 1;
      var sum = 0;
      var count = 0;
      for (var yy = sy0; yy < sy1 && yy < source.height; yy++) {
        final row = yy * source.width;
        for (var xx = sx0; xx < sx1 && xx < source.width; xx++) {
          sum += source.pixels[row + xx];
          count++;
        }
      }
      pixels[y * width + x] = count == 0 ? 0 : sum ~/ count;
    }
  }
  return GrayImage(width: width, height: height, pixels: pixels);
}
