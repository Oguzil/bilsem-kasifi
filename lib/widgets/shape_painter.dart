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
    if (item.isMirrorLine) {
      return SizedBox(
        width: size * 0.35,
        height: size,
        child: CustomPaint(painter: _MirrorLinePainter()),
      );
    }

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
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFFB703), width: 2.2),
        ),
        alignment: Alignment.center,
        child: Text(
          '?',
          style: TextStyle(
            fontSize: size * 0.5,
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

    if (item.quadColors != null && item.quadColors!.length == 4) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.black26, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(child: Container(color: item.quadColors![0])),
                  Expanded(child: Container(color: item.quadColors![1])),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  Expanded(child: Container(color: item.quadColors![2])),
                  Expanded(child: Container(color: item.quadColors![3])),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (item.text != null) {
      return Container(
        width: size,
        height: size,
                decoration: BoxDecoration(
          color: item.color.withAlpha(25),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: item.color.withAlpha(115), width: 1.8),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Text(
              item.text!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: size * 0.38,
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
      child: CustomPaint(painter: _ShapePainter(item)),
    );
  }
}

class _MirrorLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF3F51B5)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    double y = 4;
    while (y < size.height - 4) {
      canvas.drawLine(Offset(size.width / 2, y), Offset(size.width / 2, y + 7), paint);
      y += 12;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
    if (item.flipX) canvas.scale(-1, 1);
    canvas.rotate(item.rotationSteps * (pi / 4));

    final path = _buildPath(item.shape ?? ShapeType.circle, radius);
    canvas.drawShadow(path, Colors.black.withAlpha(40), 3, false);

    final fillPaint = Paint()
      ..color = item.filled ? item.color : Colors.white
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = item.filled ? Color.lerp(item.color, Colors.black, 0.25)! : item.color
      ..strokeWidth = item.filled ? 2.0 : 3.2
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
          Rect.fromCenter(center: Offset.zero, width: r * 1.72, height: r * 1.72),
          const Radius.circular(6),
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
      oldDelegate.item.signature !=item.signature;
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
      ..color = Colors.white.withAlpha(185)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        for (int z = 0; z < grid[r][c]; z++) {
          final cx = originX + (c - r) * (tileW * 0.88);
          final cy = originY + (c + r) * (tileH * 0.88) - z * (tileH * 1.15);
          _drawCube(canvas, Offset(cx, cy), tileW * 0.88, tileH * 0.88,
              topPaint, leftPaint, rightPaint, borderPaint);
        }
      }
    }
  }

  void _drawCube(Canvas canvas, Offset c, double dx, double dy, Paint top,
      Paint left, Paint right, Paint border) {
    final h = dy * 1.15;
    final topP = Path()
      ..moveTo(c.dx, c.dy - dy)
      ..lineTo(c.dx + dx, c.dy)
      ..lineTo(c.dx, c.dy + dy)
      ..lineTo(c.dx - dx, c.dy)
      ..close();
    final leftP = Path()
      ..moveTo(c.dx - dx, c.dy)
      ..lineTo(c.dx, c.dy + dy)
      ..lineTo(c.dx, c.dy + dy + h)
      ..lineTo(c.dx - dx, c.dy + h)
      ..close();
    final rightP = Path()
      ..moveTo(c.dx + dx, c.dy)
      ..lineTo(c.dx, c.dy + dy)
      ..lineTo(c.dx, c.dy + dy + h)
      ..lineTo(c.dx + dx, c.dy + h)
      ..close();
    canvas.drawPath(leftP, left);
    canvas.drawPath(rightP, right);
    canvas.drawPath(topP, top);
    canvas.drawPath(leftP, border);
    canvas.drawPath(rightP, border);
    canvas.drawPath(topP, border);
  }

  @override
  bool shouldRepaint(covariant _IsometricCubePainter oldDelegate) => true;
}

class ConfettiBurst extends StatelessWidget {
  final Animation<double> animation;
  const ConfettiBurst({super.key, required this.animation});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: animation,
        builder: (_, __) => CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(animation.value),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  _ConfettiPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final colors = [
      const Color(0xFFFF595E),
      const Color(0xFFFFCA3A),
      const Color(0xFF8AC926),
      const Color(0xFF1982C4),
      const Color(0xFF6A4C93),
    ];
    final rng = Random(42);
    for (int i = 0; i < 36; i++) {
      final startX = size.width * (0.1 + rng.nextDouble() * 0.8);
      final vx = (rng.nextDouble() - 0.5) * 140;
      final vy = -120 - rng.nextDouble() * 180;
      final x = startX + vx * t;
      final y = size.height * 0.45 + vy * t + 420 * t * t;
      final paint = Paint()..color = colors[i % colors.length].withAlpha(((1 - t) * 255).round());
      canvas.drawCircle(Offset(x, y), 5 + rng.nextDouble() * 4, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => oldDelegate.t != t;
}
