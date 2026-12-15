import 'package:flutter/material.dart';

import '../engine/local_counter.dart';

class BlobOverlay extends StatelessWidget {
  const BlobOverlay({
    super.key,
    required this.boxes,
    required this.imageAspect,
    required this.color,
  });

  final List<NormBox> boxes;
  final double imageAspect;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _BlobPainter(
          boxes: boxes,
          imageAspect: imageAspect,
          color: color,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _BlobPainter extends CustomPainter {
  _BlobPainter({
    required this.boxes,
    required this.imageAspect,
    required this.color,
  });

  final List<NormBox> boxes;
  final double imageAspect;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (imageAspect <= 0 || size.isEmpty) return;
    final canvasAspect = size.width / size.height;
    final Rect fitted;
    if (imageAspect > canvasAspect) {
      final height = size.width / imageAspect;
      final top = (size.height - height) / 2;
      fitted = Rect.fromLTWH(0, top, size.width, height);
    } else {
      final width = size.height * imageAspect;
      final left = (size.width - width) / 2;
      fitted = Rect.fromLTWH(left, 0, width, size.height);
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    for (final box in boxes) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            fitted.left + box.left * fitted.width,
            fitted.top + box.top * fitted.height,
            box.width * fitted.width,
            box.height * fitted.height,
          ),
          const Radius.circular(4),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BlobPainter oldDelegate) {
    return oldDelegate.imageAspect != imageAspect ||
        oldDelegate.color != color ||
        oldDelegate.boxes.length != boxes.length;
  }
}
