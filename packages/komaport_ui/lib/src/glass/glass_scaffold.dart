// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/glass/glass_theme.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:motor/motor.dart';

/// Descriptor for one destination inside [GlassTabBar].
@immutable
final class GlassTab {
  const GlassTab({
    required this.label,
    required this.icon,
  });

  final String label;
  final Widget icon;
}

/// Floating top navigation header aligned with [GlassScaffold].
final class GlassAppBar extends StatelessWidget {
  const GlassAppBar({
    this.title,
    this.centerTitle = false,
    this.actions = const <Widget>[],
    this.leading,
    super.key,
  });

  final Widget? title;
  final bool centerTitle;
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final Widget trailingActions = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (int i, Widget action) in actions.indexed) ...<Widget>[
          if (i > 0) const SizedBox(width: 8),
          action,
        ],
      ],
    );

    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 56,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
          child: centerTitle
              ? Stack(
                  alignment: AlignmentDirectional.center,
                  children: <Widget>[
                    if (leading != null)
                      PositionedDirectional(
                        start: 0,
                        child: leading!,
                      ),
                    if (title != null) title!,
                    if (actions.isNotEmpty)
                      PositionedDirectional(
                        end: 0,
                        child: trailingActions,
                      ),
                  ],
                )
              : Row(
                  children: <Widget>[
                    if (leading != null) ...<Widget>[
                      leading!,
                      const SizedBox(width: 10),
                    ],
                    if (title != null) Expanded(child: title!) else const Spacer(),
                    if (actions.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 10),
                      trailingActions,
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// Full-bleed scaffold layering content behind floating Liquid Glass chrome
/// with optional soft edge-fade scrims.
final class GlassScaffold extends StatelessWidget {
  const GlassScaffold({
    required this.body,
    this.background,
    this.appBar,
    this.bottomBar,
    this.bodyOverlays = const <Widget>[],
    this.edgeFade = true,
    super.key,
  });

  final Widget? background;
  final Widget body;
  final Widget? appBar;
  final Widget? bottomBar;
  final List<Widget> bodyOverlays;
  final bool edgeFade;

  @override
  Widget build(BuildContext context) {
    final Color scrimBase = Theme.of(context).scaffoldBackgroundColor;

    return BackdropGroup(
      child: Stack(
        children: <Widget>[
          if (background != null) PositionedDirectional(top: 0, bottom: 0, start: 0, end: 0, child: background!),
          PositionedDirectional(top: 0, bottom: 0, start: 0, end: 0, child: body),
          if (edgeFade && appBar != null)
            PositionedDirectional(
              top: 0,
              start: 0,
              end: 0,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.topCenter,
                      end: AlignmentDirectional.bottomCenter,
                      colors: <Color>[
                        scrimBase.withValues(alpha: 0.55),
                        scrimBase.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                  child: const SafeArea(
                    bottom: false,
                    child: SizedBox(height: 68),
                  ),
                ),
              ),
            ),
          if (edgeFade && bottomBar != null)
            PositionedDirectional(
              bottom: 0,
              start: 0,
              end: 0,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.bottomCenter,
                      end: AlignmentDirectional.topCenter,
                      colors: <Color>[
                        scrimBase.withValues(alpha: 0.6),
                        scrimBase.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                  child: const SafeArea(
                    top: false,
                    child: SizedBox(height: 88),
                  ),
                ),
              ),
            ),
          if (appBar != null)
            PositionedDirectional(
              top: 0,
              start: 0,
              end: 0,
              child: appBar!,
            ),
          if (bottomBar != null)
            PositionedDirectional(
              bottom: 0,
              start: 0,
              end: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
                  child: bottomBar,
                ),
              ),
            ),
          ...bodyOverlays,
        ],
      ),
    );
  }
}

/// Floating iOS 26/27 Liquid Glass bottom tab dock featuring a single shared
/// [LiquidGlassCapture], touch-reactive [GlassGlow], and a sliding clear
/// refractive jelly lens driven by `motor` springs.
final class GlassTabBar extends StatefulWidget {
  const GlassTabBar.bottom({
    required this.tabs,
    required this.selectedIndex,
    required this.onTabSelected,
    this.selectedIconColor,
    this.unselectedIconColor,
    this.selectedLabelColor,
    this.unselectedLabelColor,
    this.selectedLabelStyle,
    this.unselectedLabelStyle,
    super.key,
  });

  final List<GlassTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final Color? selectedIconColor;
  final Color? unselectedIconColor;
  final Color? selectedLabelColor;
  final Color? unselectedLabelColor;
  final TextStyle? selectedLabelStyle;
  final TextStyle? unselectedLabelStyle;

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

final class _GlassTabBarState extends State<GlassTabBar> {
  static const double _barHeight = 64;
  static const double _lensInset = 4;

  double? _dragFraction;
  bool _isPressed = false;

  int get _safeSelectedIndex => widget.tabs.isEmpty ? 0 : widget.selectedIndex.clamp(0, widget.tabs.length - 1);

  double _fractionForLocalDx(double dx, double width, TextDirection direction) {
    final int count = widget.tabs.length;
    if (count <= 1 || width <= 0) return 0;
    final double usableWidth = (width - (_lensInset * 2)).clamp(1.0, double.infinity);
    final double tabWidth = usableWidth / count;
    final double adjustedX = direction == TextDirection.rtl ? (width - dx) : dx;
    final double raw = (adjustedX - _lensInset - (tabWidth / 2)) / tabWidth;
    return raw.clamp(0.0, (count - 1).toDouble());
  }

  void _commitDrag() {
    final double? fraction = _dragFraction;
    setState(() {
      _dragFraction = null;
      _isPressed = false;
    });
    if (fraction != null && widget.tabs.isNotEmpty) {
      final int target = fraction.round().clamp(0, widget.tabs.length - 1);
      if (target != _safeSelectedIndex) {
        widget.onTabSelected(target);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tabs.isEmpty) {
      return const SizedBox.shrink();
    }

    final GlassThemeData theme = GlassTheme.of(context);
    final Brightness brightness = theme.brightness ?? Theme.of(context).brightness;
    final LiquidGlassSettings settings = theme.settingsFor(brightness);
    final LiquidGlassAppearance appearance = theme.appearanceFor(brightness);
    final bool effectiveFake = theme.fake || MediaQuery.highContrastOf(context);
    final List<BoxShadow> shadows = theme.shadowsFor(brightness);
    final TextDirection textDirection = Directionality.of(context);

    final Color activeIconColor =
        widget.selectedIconColor ?? (brightness == Brightness.dark ? const Color(0xFFF5F5F7) : const Color(0xFF1C1C1E));
    final Color inactiveIconColor =
        widget.unselectedIconColor ??
        (brightness == Brightness.dark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73));
    final Color activeLabelColor = widget.selectedLabelColor ?? activeIconColor;
    final Color inactiveLabelColor = widget.unselectedLabelColor ?? inactiveIconColor;

    final TextStyle activeTextStyle = (widget.selectedLabelStyle ?? const TextStyle(fontSize: 11)).copyWith(
      color: activeLabelColor,
      fontWeight: widget.selectedLabelStyle?.fontWeight ?? FontWeight.w600,
    );
    final TextStyle inactiveTextStyle = (widget.unselectedLabelStyle ?? const TextStyle(fontSize: 11)).copyWith(
      color: inactiveLabelColor,
      fontWeight: widget.unselectedLabelStyle?.fontWeight ?? FontWeight.w500,
    );

    final double targetPosition = _dragFraction ?? _safeSelectedIndex.toDouble();
    final int visualActiveIndex = targetPosition.round().clamp(0, widget.tabs.length - 1);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SizedBox(
          height: _barHeight,
          width: double.infinity,
          child: LiquidGlassCapture(
            child: LiquidGlassLayer(
              settings: settings,
              defaultAppearance: appearance,
              fake: effectiveFake,
              child: LiquidGlass(
                shape: const LiquidRoundedSuperellipse(borderRadius: 32),
                clipBehavior: Clip.none,
                shadows: shadows,
                child: GlassGlow(
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      final double totalWidth = constraints.maxWidth;
                      final double usableWidth = (totalWidth - (_lensInset * 2)).clamp(1.0, double.infinity);
                      final double tabWidth = usableWidth / widget.tabs.length;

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
                                final double clampedPos = position.clamp(0.0, (widget.tabs.length - 1).toDouble());
                                return PositionedDirectional(
                                  top: _lensInset,
                                  bottom: _lensInset,
                                  start: _lensInset + (clampedPos * tabWidth),
                                  width: tabWidth,
                                  child: child!,
                                );
                              },
                              child: SingleMotionBuilder(
                                value: _isPressed ? 1.08 : 1.0,
                                motion: const Motion.smoothSpring(
                                  duration: Duration(milliseconds: 220),
                                  snapToEnd: true,
                                ),
                                builder: (BuildContext context, double scale, Widget? child) {
                                  return Transform.scale(
                                    scale: scale.clamp(0.01, 2.0),
                                    child: child,
                                  );
                                },
                                child: LiquidGlass.withOwnLayer(
                                  settings: theme.lensSettings,
                                  appearance: theme.lensAppearance,
                                  fake: effectiveFake,
                                  shape: const LiquidRoundedSuperellipse(borderRadius: 28),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ),
                            PositionedDirectional(
                              top: 0,
                              bottom: 0,
                              start: 0,
                              end: 0,
                              child: Padding(
                                padding: const EdgeInsetsDirectional.symmetric(horizontal: _lensInset),
                                child: Row(
                                  children: <Widget>[
                                    for (final (int i, GlassTab tab) in widget.tabs.indexed)
                                      Expanded(
                                        child: _GlassTabItem(
                                          tab: tab,
                                          selected: i == visualActiveIndex,
                                          iconColor: i == visualActiveIndex ? activeIconColor : inactiveIconColor,
                                          labelStyle: i == visualActiveIndex ? activeTextStyle : inactiveTextStyle,
                                          onTapDown: () => setState(() => _isPressed = true),
                                          onTapCancel: () => setState(() => _isPressed = false),
                                          onTap: () {
                                            setState(() => _isPressed = false);
                                            if (i != _safeSelectedIndex) {
                                              widget.onTabSelected(i);
                                            }
                                          },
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
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _GlassTabItem extends StatelessWidget {
  const _GlassTabItem({
    required this.tab,
    required this.selected,
    required this.iconColor,
    required this.labelStyle,
    required this.onTapDown,
    required this.onTapCancel,
    required this.onTap,
  });

  final GlassTab tab;
  final bool selected;
  final Color iconColor;
  final TextStyle labelStyle;
  final VoidCallback onTapDown;
  final VoidCallback onTapCancel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => onTapDown(),
          onTapCancel: onTapCancel,
          onTap: onTap,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IconTheme.merge(
                  data: IconThemeData(color: iconColor),
                  child: tab.icon,
                ),
                const SizedBox(height: 2),
                Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: labelStyle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
