import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

class ScannerOverlay extends StatefulWidget {
  const ScannerOverlay({super.key, this.size = 260});
  final double size;

  @override
  State<ScannerOverlay> createState() => _ScannerOverlayState();
}

class _ScannerOverlayState extends State<ScannerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        // Dim outside frame (cutout via path difference — works on Impeller & Skia)
        Positioned.fill(
          child: CustomPaint(
            painter: _ScrimPainter(cutoutSize: widget.size, radius: 24),
          ),
        ),
        // Frame corners
        Center(
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(painter: _CornersPainter()),
          ),
        ),
        // Scan line
        Center(
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (BuildContext c, Widget? child) {
                return Align(
                  alignment: Alignment(0, -1 + 2 * _ctrl.value),
                  child: Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[
                          AppColors.accent.withOpacity(0),
                          AppColors.accent,
                          AppColors.accent.withOpacity(0),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ScrimPainter extends CustomPainter {
  _ScrimPainter({required this.cutoutSize, required this.radius});

  final double cutoutSize;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect full = Offset.zero & size;
    final Rect hole = Rect.fromCenter(
      center: full.center,
      width: cutoutSize,
      height: cutoutSize,
    );
    final Path path = Path.combine(
      PathOperation.difference,
      Path()..addRect(full),
      Path()..addRRect(RRect.fromRectAndRadius(hole, Radius.circular(radius))),
    );
    canvas.drawPath(path, Paint()..color = Colors.black54);
  }

  @override
  bool shouldRepaint(covariant _ScrimPainter oldDelegate) =>
      oldDelegate.cutoutSize != cutoutSize || oldDelegate.radius != radius;
}

class _CornersPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()
      ..color = AppColors.accent
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const double l = 28;
    // Top-left
    canvas.drawLine(const Offset(0, 0), const Offset(l, 0), p);
    canvas.drawLine(const Offset(0, 0), const Offset(0, l), p);
    // Top-right
    canvas.drawLine(Offset(size.width, 0), Offset(size.width - l, 0), p);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width, l), p);
    // Bottom-left
    canvas.drawLine(Offset(0, size.height), Offset(l, size.height), p);
    canvas.drawLine(Offset(0, size.height), Offset(0, size.height - l), p);
    // Bottom-right
    canvas.drawLine(Offset(size.width, size.height), Offset(size.width - l, size.height), p);
    canvas.drawLine(Offset(size.width, size.height), Offset(size.width, size.height - l), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
