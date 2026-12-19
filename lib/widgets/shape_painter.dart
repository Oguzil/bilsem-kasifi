import 'dart:math';
import 'package:flutter/material.dart';
import '../models/bilsem_models.dart';

class VisualItemWidget extends StatelessWidget {
  final VisualItem item;
  final double size;

  const VisualItemWidget({
    super.key,
    required this.item,
    this.size = 56,
  });

  @override
  Widget build(BuildContext context) {
    if (item.isMissing) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFF3C4), Color(0xFFFFE082)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFFB703), width: 2.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFFB703).withAlpha(65),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          '?',
          style: TextStyle(
            fontSize: size * 0.52,
            fontWeight: FontWeight.w900,
            color: const Color(0xFFD97706),
          ),
        ),
      );
    }

    if (item.cubeGrid != null) {
      return SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _IsometricCubePainter(item.cubeGrid!, item.color),
        ),
      );
    }

    if (item.text != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: item.color.withAlpha(25),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: item.color.withAlpha(110), width: 1.8),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Text(
              item.text!,
              style: TextStyle(
                fontSize: size * 0.42,
                fontWeight: FontWeight.w900,
                color: item.color,
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ShapePainter(item),
      ),
    );
  }
}

class _ShapePainter extends CustomPainter {
  final VisualItem item;
  _ShapePainter(this.item);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) * 0.38;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(item.rotationSteps * (pi / 4));

    final path = _buildPath(item.shape ?? ShapeType.circle, radius);

    // Hafif 3D gölge
    canvas.drawShadow(path, Colors.black.withAlpha(45), 4, false);

    final fillPaint = Paint()
      ..color = item.filled ? item.color : Colors.white
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = item.filled ? Color.lerp(item.color, Colors.black, 0.25)! : item.color
      ..strokeWidth = item.filled ? 2.2 : 3.4
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);

    if (item.count > 1) {
      final dotPaint = Paint()
        ..color = item.filled ? Colors.white : item.color
        ..style = PaintingStyle.fill;
      for (final o in _dotOffsets(item.count, radius * 0.34)) {
        canvas.drawCircle(o, radius * 0.13, dotPaint);
      }
    }

    canvas.restore();
  }

  List<Offset> _dotOffsets(int count, double r) {
    if (count == 2) return [Offset(-r, 0), Offset(r, 0)];
    if (count == 3) return [Offset(0, -r), Offset(-r, r * 0.8), Offset(r, r * 0.8)];
    return [Offset(-r, -r), Offset(r, -r), Offset(-r, r), Offset(r, r)];
  }

  Path _buildPath(ShapeType type, double r) {
    final path = Path();
    switch (type) {
      case ShapeType.circle:
        path.addOval(Rect.fromCircle(center: Offset.zero, radius: r));
        break;
      case ShapeType.square:
        path.addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: r * 1.75, height: r * 1.75),
          const Radius.circular(8),
        ));
        break;
      case ShapeType.triangle:
        path.moveTo(0, -r);
        path.lineTo(r * 0.95, r * 0.8);
        path.lineTo(-r * 0.95, r * 0.8);
        path.close();
        break;
      case ShapeType.diamond:
        path.moveTo(0, -r);
        path.lineTo(r * 0.85, 0);
        path.lineTo(0, r);
        path.lineTo(-r * 0.85, 0);
        path.close();
        break;
      case ShapeType.hexagon:
        for (int i = 0; i < 6; i++) {
          final a = (pi / 3) * i - pi / 2;
          final x = r * cos(a);
          final y = r * sin(a);
          if (i == 0) path.moveTo(x, y);
          else path.lineTo(x, y);
        }
        path.close();
        break;
      case ShapeType.star:
        for (int i = 0; i < 10; i++) {
          final rad = i.isEven ? r : r * 0.46;
          final a = (pi / 5) * i - pi / 2;
          final x = rad * cos(a);
          final y = rad * sin(a);
          if (i == 0) path.moveTo(x, y);
          else path.lineTo(x, y);
        }
        path.close();
        break;
      case ShapeType.arrow:
        path.moveTo(0, -r);
        path.lineTo(r * 0.85, -r * 0.1);
        path.lineTo(r * 0.35, -r * 0.1);
        path.lineTo(r * 0.35, r);
        path.lineTo(-r * 0.35, r);
        path.lineTo(-r * 0.35, -r * 0.1);
        path.lineTo(-r * 0.85, -r * 0.1);
        path.close();
        break;
    }
    return path;
  }

  @override
  bool shouldRepaint(covariant _ShapePainter oldDelegate) =>
      oldDelegate.item.signature != item.signature;
}

class _IsometricCubePainter extends CustomPainter {
  final List<List<int>> grid;
  final Color baseColor;

  _IsometricCubePainter(this.grid, this.baseColor);

  @override
  void paint(Canvas canvas, Size size) {
    final rows = grid.length;
    final cols = grid[0].length;
    final tileW = size.width / (rows + cols + 1.2);
    final tileH = tileW * 0.56;
    final originX = size.width / 2;
    final originY = size.height * 0.56;

    final topPaint = Paint()..color = Color.lerp(baseColor, Colors.white, 0.25)!;
    final leftPaint = Paint()..color = baseColor;
    final rightPaint = Paint()..color = Color.lerp(baseColor, Colors.black, 0.22)!;
    final borderPaint = Paint()
      ..color = Colors.white.withAlpha(180)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final height = grid[r][c];
        for (int z = 0; z < height; z++) {
          final cx = originX + (c - r) * (tileW * 0.88);
          final cy = originY + (c + r) * (tileH * 0.88) - z * (tileH * 1.15);
          _drawCube(canvas, Offset(cx, cy), tileW * 0.88, tileH * 0.88,
              topPaint, leftPaint, rightPaint, borderPaint);
        }
      }
    }
  }

  void _drawCube(
    Canvas canvas,
    Offset center,
    double dx,
    double dy,
    Paint top,
    Paint left,
    Paint right,
    Paint border,
  ) {
    final h = dy * 1.15;
    final topPath = Path()
      ..moveTo(center.dx, center.dy - dy)
      ..lineTo(center.dx + dx, center.dy)
      ..lineTo(center.dx, center.dy + dy)
      ..lineTo(center.dx - dx, center.dy)
      ..close();

    final leftPath = Path()
      ..moveTo(center.dx - dx, center.dy)
      ..lineTo(center.dx, center.dy + dy)
      ..lineTo(center.dx, center.dy + dy + h)
      ..lineTo(center.dx - dx, center.dy + h)
      ..close();

    final rightPath = Path()
      ..moveTo(center.dx + dx, center.dy)
      ..lineTo(center.dx, center.dy + dy)
      ..lineTo(center.dx, center.dy + dy + h)
      ..lineTo(center.dx + dx, center.dy + h)
      ..close();

    canvas.drawPath(leftPath, left);
    canvas.drawPath(rightPath, right);
    canvas.drawPath(topPath, top);
    canvas.drawPath(leftPath, border);
    canvas.drawPath(rightPath, border);
    canvas.drawPath(topPath, border);
  }

  @override
  bool shouldRepaint(covariant _IsometricCubePainter oldDelegate) => true;
}
w
