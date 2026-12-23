import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/glass/glass_container.dart';
import 'package:komaport_ui/src/glass/glass_materialize.dart';
import 'package:komaport_ui/src/glass/glass_theme.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Draggable bottom modal sheet supporting half/expanded detents and fling
/// dismissal with either a solid elevated surface or refractive Liquid Glass.
final class GlassModalSheet extends StatefulWidget {
  const GlassModalSheet({
    required this.builder,
    this.halfSize = 0.7,
    this.surfaceStyle = GlassSurfaceStyle.solid,
    this.expandedColor,
    this.expandedDarkColor,
    super.key,
  });

  final WidgetBuilder builder;
  final double halfSize;
  final GlassSurfaceStyle surfaceStyle;
  final Color? expandedColor;
  final Color? expandedDarkColor;

  /// Presents a dismissible modal route hosting [GlassModalSheet].
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    double halfSize = 0.7,
    GlassSurfaceStyle surfaceStyle = GlassSurfaceStyle.solid,
    Color? expandedColor,
    Color? expandedDarkColor,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: const Color(0x6B000000),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (BuildContext dialogContext, Animation<double> _, Animation<double> _) {
        return Align(
          alignment: AlignmentDirectional.bottomCenter,
          child: GlassModalSheet(
            builder: builder,
            halfSize: halfSize,
            surfaceStyle: surfaceStyle,
            expandedColor: expandedColor,
            expandedDarkColor: expandedDarkColor,
          ),
        );
      },
      transitionBuilder:
          (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
            Widget child,
          ) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            );
          },
    );
  }

  @override
  State<GlassModalSheet> createState() => _GlassModalSheetState();
}

final class _GlassModalSheetState extends State<GlassModalSheet> {
  static const double _maxDetent = 0.94;
  late double _fraction = widget.halfSize.clamp(0.3, _maxDetent);
  bool _dragging = false;

  void _handleDragUpdate(DragUpdateDetails details, double screenHeight) {
    if (screenHeight <= 0) return;
    final double deltaFraction = -details.delta.dy / screenHeight;
    setState(() {
      _dragging = true;
      _fraction = (_fraction + deltaFraction).clamp(0.2, _maxDetent);
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    final double velocity = details.primaryVelocity ?? 0.0;
    final double half = widget.halfSize.clamp(0.3, _maxDetent);
    final double midpoint = (half + _maxDetent) / 2;

    if (velocity > 650 || _fraction < half * 0.55) {
      Navigator.of(context).maybePop();
      return;
    }

    setState(() {
      _dragging = false;
      if (velocity < -650 || _fraction >= midpoint) {
        _fraction = _maxDetent;
      } else {
        _fraction = half;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final double screenHeight = media.size.height;
    final double targetHeight = (screenHeight * _fraction).clamp(160.0, screenHeight * _maxDetent);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final grabberColor = isDark ? const Color(0x4DFFFFFF) : const Color(0x3D000000);
    final Color solidFill = isDark
        ? (widget.expandedDarkColor ?? const Color(0xFF1C1C1E))
        : (widget.expandedColor ?? const Color(0xFFF2F2F7));

    const shape = BorderRadiusDirectional.vertical(top: Radius.circular(28));
    final Widget body = Column(
      children: <Widget>[
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (DragUpdateDetails details) => _handleDragUpdate(details, screenHeight),
          onVerticalDragEnd: _handleDragEnd,
          onVerticalDragCancel: () => setState(() => _dragging = false),
          child: SizedBox(
            width: double.infinity,
            height: 22,
            child: Center(
              child: Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: grabberColor,
                  borderRadius: BorderRadiusDirectional.circular(2.5),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: Material(
            type: MaterialType.transparency,
            child: widget.builder(context),
          ),
        ),
      ],
    );

    final Widget surface = widget.surfaceStyle == GlassSurfaceStyle.solid
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: solidFill,
              borderRadius: shape,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: isDark ? const Color(0x70000000) : const Color(0x28000000),
                  blurRadius: 32,
                  offset: const Offset(0, -6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: shape,
              child: body,
            ),
          )
        : ClipRRect(
            borderRadius: shape,
            child: GlassContainer(
              useOwnLayer: true,
              shape: const LiquidRoundedSuperellipse(borderRadius: 28),
              child: body,
            ),
          );

    return AnimatedContainer(
      duration: _dragging ? Duration.zero : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      width: double.infinity,
      height: targetHeight,
      constraints: BoxConstraints(maxHeight: screenHeight * _maxDetent),
      child: surface,
    );
  }
}

/// Floating refractive toast notification displayed near the bottom of the
/// root [Overlay] with [GlassMaterialize] entrance and exit animations.
abstract final class GlassToast {
  static void show(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 2),
  }) {
    final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (BuildContext _) => _GlassToastOverlay(
        message: message,
        duration: duration,
        onDismissed: () {
          if (entry.mounted) {
            entry.remove();
          }
        },
      ),
    );
    overlay.insert(entry);
  }
}

final class _GlassToastOverlay extends StatefulWidget {
  const _GlassToastOverlay({
    required this.message,
    required this.duration,
    required this.onDismissed,
  });

  final String message;
  final Duration duration;
  final VoidCallback onDismissed;

  @override
  State<_GlassToastOverlay> createState() => _GlassToastOverlayState();
}

final class _GlassToastOverlayState extends State<_GlassToastOverlay> {
  static const Duration _transitionDuration = Duration(milliseconds: 240);

  bool _visible = false;
  Timer? _hideTimer;
  Timer? _removeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _visible = true);
      }
    });
    _hideTimer = Timer(widget.duration, () {
      if (!mounted) return;
      setState(() => _visible = false);
      _removeTimer = Timer(_transitionDuration, widget.onDismissed);
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _removeTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF1C1C1E);

    return PositionedDirectional(
      bottom: 32,
      start: 24,
      end: 24,
      child: IgnorePointer(
        child: Center(
          child: GlassMaterialize(
            visible: _visible,
            duration: _transitionDuration,
            child: GlassContainer(
              useOwnLayer: true,
              shape: const LiquidRoundedSuperellipse(borderRadius: 24),
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 18, vertical: 11),
              child: Text(
                widget.message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: labelColor,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
