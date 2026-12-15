import 'gray_image.dart';

/// Hash rata-rata 8×8. Cocok untuk mengenali frame yang sama tanpa mengirim ulang.
String averageHashHex(GrayImage source) {
  const cells = 8;
  final values = List<int>.filled(cells * cells, 0);
  var total = 0;
  for (var y = 0; y < cells; y++) {
    final sy0 = (y * source.height / cells).floor();
    var sy1 = ((y + 1) * source.height / cells).floor();
    if (sy1 <= sy0) sy1 = (sy0 + 1).clamp(0, source.height);
    for (var x = 0; x < cells; x++) {
      final sx0 = (x * source.width / cells).floor();
      var sx1 = ((x + 1) * source.width / cells).floor();
      if (sx1 <= sx0) sx1 = (sx0 + 1).clamp(0, source.width);
      var sum = 0;
      var count = 0;
      for (var yy = sy0; yy < sy1 && yy < source.height; yy++) {
        final row = yy * source.width;
        for (var xx = sx0; xx < sx1 && xx < source.width; xx++) {
          sum += source.pixels[row + xx];
          count++;
        }
      }
      final value = count == 0 ? 0 : sum ~/ count;
      final index = y * cells + x;
      values[index] = value;
      total += value;
    }
  }
  final mean = total / (cells * cells);
  final buffer = StringBuffer();
  for (var nibble = 0; nibble < 16; nibble++) {
    var value = 0;
    for (var bit = 0; bit < 4; bit++) {
      if (values[nibble * 4 + bit] >= mean) value |= 1 << bit;
    }
    buffer.write(value.toRadixString(16));
  }
  return buffer.toString();
}

int hammingHex(String left, String right) {
  if (left.length != right.length || left.isEmpty) return 64;
  var count = 0;
  for (var i = 0; i < left.length; i++) {
    final a = int.tryParse(left[i], radix: 16);
    final b = int.tryParse(right[i], radix: 16);
    if (a == null || b == null) return 64;
    var bits = a ^ b;
    while (bits != 0) {
      count += bits & 1;
      bits >>= 1;
    }
  }
  return count;
}

double sharpnessOf(GrayImage image) {
  if (image.width < 3 || image.height < 3) return 0;
  var sum = 0;
  var count = 0;
  for (var y = 1; y < image.height - 1; y += 2) {
    final row = y * image.width;
    for (var x = 1; x < image.width - 1; x += 2) {
      final center = image.pixels[row + x];
      sum += (center - image.pixels[row + x - 1]).abs();
      sum += (center - image.pixels[row - image.width + x]).abs();
      count++;
    }
  }
  if (count == 0) return 0;
  return sum / count;
}
