import 'package:flutter/material.dart';

class MarketSparklineWidget extends StatelessWidget {
  final List<double> dataPoints;
  final bool isPositive;
  final double width;
  final double height;
  final bool showFill;

  const MarketSparklineWidget({
    super.key,
    required this.dataPoints,
    required this.isPositive,
    this.width = 64,
    this.height = 32,
    this.showFill = true,
  });

  @override
  Widget build(BuildContext context) {
    if (dataPoints.isEmpty) {
      return SizedBox(
        width: width,
        height: height,
        child: Center(
          child: Container(
            height: 2,
            color: Colors.grey.withValues(alpha: 0.3),
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: CustomPaint(
        size: Size(width, height),
        painter: _SparklinePainter(
          points: dataPoints,
          color: isPositive ? const Color(0xFF10B981) : const Color(0xFFEF4444),
          showFill: showFill,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> points;
  final Color color;
  final bool showFill;

  _SparklinePainter({
    required this.points,
    required this.color,
    required this.showFill,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    if (points.length == 1) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(0, size.height / 2),
        Offset(size.width, size.height / 2),
        paint,
      );
      return;
    }

    double minY = points.reduce((a, b) => a < b ? a : b);
    double maxY = points.reduce((a, b) => a > b ? a : b);
    if ((maxY - minY).abs() < 0.0001) {
      maxY += 1.0;
      minY -= 1.0;
    }

    final double rangeY = maxY - minY;
    final double stepX = size.width / (points.length - 1);

    final linePath = Path();
    final fillPath = Path();

    final List<Offset> offsets = [];
    for (int i = 0; i < points.length; i++) {
      final x = i * stepX;
      final normalizedY = (points[i] - minY) / rangeY;
      // Invert Y coordinate since canvas 0 is at the top
      final y = size.height - (normalizedY * (size.height - 6)) - 3;
      offsets.add(Offset(x, y));
    }

    linePath.moveTo(offsets[0].dx, offsets[0].dy);
    fillPath.moveTo(offsets[0].dx, size.height);
    fillPath.lineTo(offsets[0].dx, offsets[0].dy);

    for (int i = 0; i < offsets.length - 1; i++) {
      final p0 = offsets[i];
      final p1 = offsets[i + 1];
      final controlPointX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(
        controlPointX,
        p0.dy,
        controlPointX,
        p1.dy,
        p1.dx,
        p1.dy,
      );
      fillPath.cubicTo(
        controlPointX,
        p0.dy,
        controlPointX,
        p1.dy,
        p1.dx,
        p1.dy,
      );
    }

    fillPath.lineTo(offsets.last.dx, size.height);
    fillPath.close();

    if (showFill) {
      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.22),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
        ..style = PaintingStyle.fill;
      canvas.drawPath(fillPath, fillPaint);
    }

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    canvas.drawPath(linePath, linePaint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.color != color;
  }
}
