import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/glass/glass_theme.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:motor/motor.dart';

/// Descriptor for one option inside a [GlassSegmentedControl].
@immutable
final class GlassSegment {
  const GlassSegment({
    required this.label,
    this.icon,
  });

  final String label;
  final Widget? icon;
}

/// Interactive iOS 26/27 capsule segmented control with a spring-animated
/// sliding thumb that lifts into a clear refractive lens while pressed or
/// scrubbed horizontally (RTL-aware).
final class GlassSegmentedControl extends StatefulWidget {
  const GlassSegmentedControl({
    required this.segments,
    required this.selectedIndex,
    required this.onSegmentSelected,
    this.useOwnLayer = false,
    this.height = 38.0,
    super.key,
  });

  final List<GlassSegment> segments;
  final int selectedIndex;
  final ValueChanged<int> onSegmentSelected;
  final bool useOwnLayer;
  final double height;

  @override
  State<GlassSegmentedControl> createState() => _GlassSegmentedControlState();
}

final class _GlassSegmentedControlState extends State<GlassSegmentedControl> {
  static const double _thumbInset = 3.0;

  double? _dragFraction;
  bool _isPressed = false;

  int get _safeSelectedIndex => widget.segments.isEmpty ? 0 : widget.selectedIndex.clamp(0, widget.segments.length - 1);

  double _fractionForLocalDx(double dx, double width, TextDirection direction) {
    final int count = widget.segments.length;
    if (count <= 1 || width <= 0) return 0;
    final double usableWidth = (width - (_thumbInset * 2)).clamp(1.0, double.infinity);
    final double segmentWidth = usableWidth / count;
    final double adjustedX = direction == TextDirection.rtl ? (width - dx) : dx;
    final double raw = (adjustedX - _thumbInset - (segmentWidth / 2)) / segmentWidth;
    return raw.clamp(0.0, (count - 1).toDouble());
  }

  void _commitDrag() {
    final double? fraction = _dragFraction;
    setState(() {
      _dragFraction = null;
      _isPressed = false;
    });
    if (fraction != null && widget.segments.isNotEmpty) {
      final int target = fraction.round().clamp(0, widget.segments.length - 1);
      if (target != _safeSelectedIndex) {
        widget.onSegmentSelected(target);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.segments.isEmpty) {
      return const SizedBox.shrink();
    }

    final GlassThemeData theme = GlassTheme.of(context);
    final Brightness brightness = theme.brightness ?? Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final bool effectiveFake = theme.fake || MediaQuery.highContrastOf(context);
    final TextDirection textDirection = Directionality.of(context);

    final trackColor = isDark ? const Color(0x18FFFFFF) : const Color(0x10000000);
    final activeLabelColor = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF1C1C1E);
    final inactiveLabelColor = isDark ? const Color(0xFFAEAEB2) : const Color(0xFF6E6E73);
    final restingTint = isDark ? const Color(0x38FFFFFF) : const Color(0xD8FFFFFF);

    final double trackRadius = widget.height / 2;
    final double thumbRadius = (widget.height - (_thumbInset * 2)).clamp(4.0, double.infinity) / 2;
    final double targetPosition = _dragFraction ?? _safeSelectedIndex.toDouble();
    final int visualActiveIndex = targetPosition.round().clamp(0, widget.segments.length - 1);
    final bool lensActive = _isPressed || _dragFraction != null;

    final LiquidGlassSettings thumbSettings = lensActive ? theme.lensSettings : theme.settingsFor(brightness);
    final LiquidGlassAppearance thumbAppearance = lensActive
        ? theme.lensAppearance
        : theme.appearanceFor(brightness, tint: restingTint);
    final LiquidShape thumbShape = LiquidRoundedSuperellipse(borderRadius: thumbRadius);
    final thumbShadows = <BoxShadow>[
      BoxShadow(
        color: isDark ? const Color(0x40000000) : const Color(0x1A000000),
        blurRadius: lensActive ? 12 : 6,
        offset: Offset(0, lensActive ? 4 : 2),
      ),
    ];

    final Widget thumbSurface = widget.useOwnLayer
        ? LiquidGlass.withOwnLayer(
            settings: thumbSettings,
            appearance: thumbAppearance,
            shape: thumbShape,
            shadows: thumbShadows,
            fake: effectiveFake,
            useBackdropGroup: true,
            child: const SizedBox.expand(),
          )
        : LiquidGlass.auto(
            settings: thumbSettings,
            appearance: thumbAppearance,
            shape: thumbShape,
            shadows: thumbShadows,
            fake: effectiveFake,
            useBackdropGroup: true,
            child: const SizedBox.expand(),
          );

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: trackColor,
          shape: LiquidRoundedSuperellipse(borderRadius: trackRadius),
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double totalWidth = constraints.maxWidth;
            final double usableWidth = (totalWidth - (_thumbInset * 2)).clamp(1.0, double.infinity);
            final double segmentWidth = usableWidth / widget.segments.length;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (DragStartDetails details) {
                setState(() {
                  _isPressed = true;
                  _dragFraction = _fractionForLocalDx(details.localPosition.dx, totalWidth, textDirection);
                });
              },
              onHorizontalDragUpdate: (DragUpdateDetails details) {
                setState(() {
                  _dragFraction = _fractionForLocalDx(details.localPosition.dx, totalWidth, textDirection);
                });
              },
              onHorizontalDragEnd: (_) => _commitDrag(),
              onHorizontalDragCancel: _commitDrag,
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  SingleMotionBuilder(
                    value: targetPosition,
                    motion: _dragFraction != null
                        ? const Motion.interactiveSpring(snapToEnd: true)
                        : const Motion.bouncySpring(snapToEnd: true),
                    builder: (BuildContext context, double position, Widget? child) {
                      final double clamped = position.clamp(0.0, (widget.segments.length - 1).toDouble());
                      return PositionedDirectional(
                        top: _thumbInset,
                        bottom: _thumbInset,
                        start: _thumbInset + (clamped * segmentWidth),
                        width: segmentWidth,
                        child: child!,
                      );
                    },
                    child: SingleMotionBuilder(
                      value: lensActive ? 1.06 : 1.0,
                      motion: const Motion.smoothSpring(
                        duration: Duration(milliseconds: 200),
                        snapToEnd: true,
                      ),
                      builder: (BuildContext context, double scale, Widget? child) {
                        return Transform.scale(
                          scale: scale.clamp(0.01, 2.0),
                          child: child,
                        );
                      },
                      child: thumbSurface,
                    ),
                  ),
                  PositionedDirectional(
                    top: 0,
                    bottom: 0,
                    start: 0,
                    end: 0,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(horizontal: _thumbInset),
                      child: Row(
                        children: <Widget>[
                          for (final (int i, GlassSegment segment) in widget.segments.indexed)
                            Expanded(
                              child: Semantics(
                                button: true,
                                selected: i == visualActiveIndex,
                                label: segment.label,
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTapDown: (_) => setState(() => _isPressed = true),
                                    onTapCancel: () => setState(() => _isPressed = false),
                                    onTap: () {
                                      setState(() => _isPressed = false);
                                      if (i != _safeSelectedIndex) {
                                        widget.onSegmentSelected(i);
                                      }
                                    },
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsetsDirectional.symmetric(horizontal: 6),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            if (segment.icon != null) ...<Widget>[
                                              IconTheme.merge(
                                                data: IconThemeData(
                                                  size: 15,
                                                  color: i == visualActiveIndex ? activeLabelColor : inactiveLabelColor,
                                                ),
                                                child: segment.icon!,
                                              ),
                                              const SizedBox(width: 5),
                                            ],
                                            Flexible(
                                              child: Text(
                                                segment.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: i == visualActiveIndex
                                                      ? FontWeight.w600
                                                      : FontWeight.w500,
                                                  letterSpacing: -0.1,
                                                  color: i == visualActiveIndex ? activeLabelColor : inactiveLabelColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Authentic iOS 26/27 `51×31` capsule toggle switch with spring thumb motion,
/// RTL-aware drag toggling, and a refractive clear-lens press state.
final class GlassSwitch extends StatefulWidget {
  const GlassSwitch({
    required this.value,
    required this.onChanged,
    this.useOwnLayer = false,
    this.activeColor,
    super.key,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool useOwnLayer;
  final Color? activeColor;

  @override
  State<GlassSwitch> createState() => _GlassSwitchState();
}

final class _GlassSwitchState extends State<GlassSwitch> {
  static const double _width = 51.0;
  static const double _height = 31.0;
  static const double _inset = 2.0;
  static const double _restThumbWidth = 27.0;
  static const double _pressedThumbWidth = 34.0;
  static const double _thumbHeight = _height - (_inset * 2);

  bool _isPressed = false;
  double? _dragFraction;

  bool get _enabled => widget.onChanged != null;

  double _fractionForLocalDx(double dx, TextDirection direction) {
    const double travel = _width - (_inset * 2) - _pressedThumbWidth;
    if (travel <= 0) return widget.value ? 1.0 : 0.0;
    final double adjustedX = direction == TextDirection.rtl ? (_width - dx) : dx;
    return ((adjustedX - _inset - (_pressedThumbWidth / 2)) / travel).clamp(0.0, 1.0);
  }

  void _commitDrag() {
    final double? fraction = _dragFraction;
    setState(() {
      _dragFraction = null;
      _isPressed = false;
    });
    if (!_enabled || fraction == null) return;
    final bool nextValue = fraction >= 0.5;
    if (nextValue != widget.value) {
      widget.onChanged?.call(nextValue);
    }
  }

  @override
  Widget build(BuildContext context) {
    final GlassThemeData theme = GlassTheme.of(context);
    final Brightness brightness = theme.brightness ?? Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final bool effectiveFake = theme.fake || MediaQuery.highContrastOf(context);
    final TextDirection textDirection = Directionality.of(context);

    final Color resolvedActive = widget.activeColor ?? Theme.of(context).colorScheme.primary;
    final inactiveTrack = isDark ? const Color(0x52787880) : const Color(0x29787880);
    final double targetPosition = _dragFraction ?? (widget.value ? 1.0 : 0.0);
    final bool visualOn = targetPosition >= 0.5;
    final baseTrackColor = visualOn ? resolvedActive : inactiveTrack;
    final Color trackColor = _enabled ? baseTrackColor : baseTrackColor.withValues(alpha: baseTrackColor.a * 0.45);
    final bool lensActive = _enabled && (_isPressed || _dragFraction != null);

    final LiquidGlassSettings thumbSettings = lensActive ? theme.lensSettings : theme.settingsFor(brightness);
    final LiquidGlassAppearance thumbAppearance = lensActive
        ? theme.lensAppearance
        : LiquidGlassAppearance.ios27Regular(
            brightness: brightness,
            tint: const Color(0xFFFFFFFF),
            visibility: _enabled ? 1.0 : 0.65,
          );
    const thumbShape = LiquidRoundedSuperellipse(borderRadius: _thumbHeight / 2);
    final thumbShadows = <BoxShadow>[
      BoxShadow(
        color: isDark ? const Color(0x45000000) : const Color(0x28000000),
        blurRadius: lensActive ? 10 : 5,
        offset: Offset(0, lensActive ? 3 : 2),
      ),
    ];

    final Widget thumbSurface = widget.useOwnLayer
        ? LiquidGlass.withOwnLayer(
            settings: thumbSettings,
            appearance: thumbAppearance,
            shape: thumbShape,
            shadows: thumbShadows,
            fake: effectiveFake,
            useBackdropGroup: true,
            child: const SizedBox.expand(),
          )
        : LiquidGlass.auto(
            settings: thumbSettings,
            appearance: thumbAppearance,
            shape: thumbShape,
            shadows: thumbShadows,
            fake: effectiveFake,
            useBackdropGroup: true,
            child: const SizedBox.expand(),
          );

    return Semantics(
      toggled: widget.value,
      enabled: _enabled,
      child: MouseRegion(
        cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled ? (_) => setState(() => _isPressed = true) : null,
          onTapCancel: _enabled ? () => setState(() => _isPressed = false) : null,
          onTap: _enabled
              ? () {
                  setState(() => _isPressed = false);
                  widget.onChanged?.call(!widget.value);
                }
              : null,
          onHorizontalDragStart: _enabled
              ? (DragStartDetails details) {
                  setState(() {
                    _isPressed = true;
                    _dragFraction = _fractionForLocalDx(details.localPosition.dx, textDirection);
                  });
                }
              : null,
          onHorizontalDragUpdate: _enabled
              ? (DragUpdateDetails details) {
                  setState(() {
                    _dragFraction = _fractionForLocalDx(details.localPosition.dx, textDirection);
                  });
                }
              : null,
          onHorizontalDragEnd: _enabled ? (_) => _commitDrag() : null,
          onHorizontalDragCancel: _enabled ? _commitDrag : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            width: _width,
            height: _height,
            decoration: ShapeDecoration(
              color: trackColor,
              shape: const LiquidRoundedSuperellipse(borderRadius: _height / 2),
            ),
            child: SingleMotionBuilder(
              value: targetPosition,
              motion: _dragFraction != null
                  ? const Motion.interactiveSpring(snapToEnd: true)
                  : const Motion.bouncySpring(snapToEnd: true),
              builder: (BuildContext context, double position, Widget? child) {
                final double clampedPos = position.clamp(0.0, 1.0);
                return SingleMotionBuilder(
                  value: lensActive ? _pressedThumbWidth : _restThumbWidth,
                  motion: const Motion.smoothSpring(
                    duration: Duration(milliseconds: 180),
                    snapToEnd: true,
                  ),
                  builder: (BuildContext context, double thumbWidth, Widget? inner) {
                    final double travel = (_width - (_inset * 2) - thumbWidth).clamp(0.0, _width);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        PositionedDirectional(
                          top: _inset,
                          start: _inset + (clampedPos * travel),
                          width: thumbWidth,
                          height: _thumbHeight,
                          child: Transform.scale(
                            scale: (lensActive ? 1.05 : 1.0).clamp(0.01, 2.0),
                            child: inner,
                          ),
                        ),
                      ],
                    );
                  },
                  child: child,
                );
              },
              child: thumbSurface,
            ),
          ),
        ),
      ),
    );
  }
}

/// Smooth custom-painted circular progress ring supporting both determinate
/// arcs ([value] in `[0, 1]`) and indeterminate spinning ([value] is `null`).
final class GlassProgressIndicator extends StatefulWidget {
  const GlassProgressIndicator.circular({
    this.value,
    this.size = 20,
    this.strokeWidth = 2.2,
    this.color,
    super.key,
  });

  final double? value;
  final double size;
  final double strokeWidth;
  final Color? color;

  @override
  State<GlassProgressIndicator> createState() => _GlassProgressIndicatorState();
}

final class _GlassProgressIndicatorState extends State<GlassProgressIndicator> with SingleTickerProviderStateMixin {
  AnimationController? _spinController;

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant GlassProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.value == null) != (widget.value == null)) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (widget.value == null) {
      _spinController ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 950),
      );
      if (!_spinController!.isAnimating) {
        _spinController!.repeat();
      }
    } else {
      _spinController?.stop();
    }
  }

  @override
  void dispose() {
    _spinController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color foreground = widget.color ?? Theme.of(context).colorScheme.primary;
    final track = isDark ? const Color(0x2EFFFFFF) : const Color(0x1E000000);

    final double? value = widget.value;
    if (value != null) {
      return SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _CircularProgressPainter(
            progress: value.clamp(0.0, 1.0),
            rotationRadians: -math.pi / 2,
            strokeWidth: widget.strokeWidth,
            color: foreground,
            trackColor: track,
          ),
        ),
      );
    }

    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _spinController!,
        builder: (BuildContext context, Widget? _) => CustomPaint(
          painter: _CircularProgressPainter(
            progress: 0.28,
            rotationRadians: (_spinController!.value * 2 * math.pi) - (math.pi / 2),
            strokeWidth: widget.strokeWidth,
            color: foreground,
            trackColor: track,
          ),
        ),
      ),
    );
  }
}

final class _CircularProgressPainter extends CustomPainter {
  const _CircularProgressPainter({
    required this.progress,
    required this.rotationRadians,
    required this.strokeWidth,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final double rotationRadians;
  final double strokeWidth;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final double radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, rotationRadians, progress * 2 * math.pi, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _CircularProgressPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.rotationRadians != rotationRadians ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}
