import 'package:flutter/material.dart';

class PulseAnimation extends StatefulWidget {
  const PulseAnimation({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.duration = const Duration(milliseconds: 1400),
  });

  final Widget child;
  final Color color;
  final Duration duration;

  @override
  State<PulseAnimation> createState() => _PulseAnimationState();
}

class _PulseAnimationState extends State<PulseAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: widget.duration)..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double t = _controller.value;
        return Stack(
          alignment: Alignment.center,
          children: <Widget>[
            for (int i = 0; i < 3; i++)
              _ring(t: (t + i / 3) % 1.0),
            child!,
          ],
        );
      },
      child: widget.child,
    );
  }

  Widget _ring({required double t}) {
    final double size = 200 + 220 * t;
    final double opacity = (1 - t).clamp(0.0, 1.0) * 0.45;
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: widget.color.withOpacity(opacity), width: 2),
        ),
      ),
    );
  }
}
