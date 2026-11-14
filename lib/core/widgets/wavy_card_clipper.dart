import 'package:flutter/material.dart';

class WavyCardClipper extends CustomClipper<Path> {
  final double waveDepth;
  final bool isFront;

  const WavyCardClipper({
    this.waveDepth = 18.0,
    this.isFront = false,
  });

  @override
  Path getClip(Size size) {
    final path = Path();
    const double radius = 24.0;

    // Start at top-left below corner radius
    path.moveTo(0, radius);
    path.quadraticBezierTo(0, 0, radius, 0);

    // Top wave curve:
    // First third is high, then smoothly curves down in the middle, then flattens towards right
    final double w = size.width;
    path.lineTo(w * 0.38, 0);
    path.cubicTo(
      w * 0.52, 0,
      w * 0.58, waveDepth,
      w * 0.72, waveDepth,
    );
    path.lineTo(w - radius, waveDepth);
    path.quadraticBezierTo(w, waveDepth, w, waveDepth + radius);

    // Right edge down to bottom-right
    path.lineTo(w, size.height - radius);
    path.quadraticBezierTo(w, size.height, w - radius, size.height);

    // Bottom edge to bottom-left
    path.lineTo(radius, size.height);
    path.quadraticBezierTo(0, size.height, 0, size.height - radius);

    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant WavyCardClipper oldClipper) =>
      oldClipper.waveDepth != waveDepth || oldClipper.isFront != isFront;
}
