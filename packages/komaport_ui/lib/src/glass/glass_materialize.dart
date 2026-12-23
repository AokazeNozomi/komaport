import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Materializes and dematerializes descendant glass surfaces using native
/// [LiquidGlassVisibility] and a subtle non-singular scale transition.
///
/// Avoids wrapping [LiquidGlass] in `Opacity` or `Transform.scale(scale: 0.0)`.
final class GlassMaterialize extends StatefulWidget {
  const GlassMaterialize({
    required this.visible,
    required this.child,
    this.duration = const Duration(milliseconds: 280),
    this.scaleFrom = 0.92,
    super.key,
  });

  final bool visible;
  final Widget child;
  final Duration duration;
  final double scaleFrom;

  @override
  State<GlassMaterialize> createState() => _GlassMaterializeState();
}

final class _GlassMaterializeState extends State<GlassMaterialize> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: widget.visible ? 1.0 : 0.0,
  );

  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void didUpdateWidget(covariant GlassMaterialize oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.visible != widget.visible) {
      if (widget.visible) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double minScale = widget.scaleFrom.clamp(0.01, 1.0);
    return AnimatedBuilder(
      animation: _curve,
      builder: (BuildContext context, Widget? child) {
        final double t = _curve.value.clamp(0.0, 1.0);
        final double scale = lerpDouble(minScale, 1.0, t)!.clamp(0.01, 1.0);
        return LiquidGlassVisibility(
          visibility: t,
          child: Transform.scale(
            scale: scale,
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
