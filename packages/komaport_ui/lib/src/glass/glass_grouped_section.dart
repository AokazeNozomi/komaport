// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/glass/glass_buttons.dart';
import 'package:komaport_ui/src/glass/glass_container.dart';
import 'package:komaport_ui/src/glass/glass_theme.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Tracks list edit mode for descendant [GlassListTile] delete controls and
/// [GlassEditButton] toggles.
final class GlassEditController extends ChangeNotifier {
  bool _isEditing = false;

  bool get isEditing => _isEditing;

  void startEditing() {
    if (_isEditing) return;
    _isEditing = true;
    notifyListeners();
  }

  void stopEditing() {
    if (!_isEditing) return;
    _isEditing = false;
    notifyListeners();
  }

  void toggle() {
    _isEditing = !_isEditing;
    notifyListeners();
  }
}

/// Provides a [GlassEditController] to a subtree of [GlassListTile] rows and
/// [GlassEditButton] controls.
final class GlassEditScope extends InheritedNotifier<GlassEditController> {
  const GlassEditScope({
    required GlassEditController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static GlassEditController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassEditScope>()?.notifier;
}

/// Refractive pill toggling the nearest [GlassEditScope] between `'Edit'` and
/// `'Done'`.
final class GlassEditButton extends StatelessWidget {
  const GlassEditButton({super.key});

  @override
  Widget build(BuildContext context) {
    final GlassEditController? controller = GlassEditScope.maybeOf(context);
    final bool isEditing = controller?.isEditing ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = Theme.of(context).colorScheme.primary;
    final labelColor = isEditing
        ? const Color(0xFFFFFFFF)
        : (isDark ? const Color(0xFFF5F5F7) : const Color(0xFF1C1C1E));

    return GlassButton.custom(
      useOwnLayer: true,
      height: 36,
      stretch: 0.12,
      style: isEditing ? GlassButtonStyle.prominent : GlassButtonStyle.regular,
      tintColor: isEditing ? accent : null,
      enabled: controller != null,
      label: isEditing ? 'Done' : 'Edit',
      onTap: () => controller?.toggle(),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 14),
        child: Text(
          isEditing ? 'Done' : 'Edit',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            color: labelColor,
          ),
        ),
      ),
    );
  }
}

/// Inset-grouped section card stacking [children] with subtle hairline
/// dividers inside a [GlassContainer].
final class GlassGroupedSection extends StatelessWidget {
  const GlassGroupedSection({
    required this.children,
    this.surfaceStyle = GlassSurfaceStyle.solid,
    this.shape = const LiquidRoundedSuperellipse(borderRadius: 16),
    this.color,
    this.useOwnLayer = false,
    super.key,
  });

  final List<Widget> children;
  final GlassSurfaceStyle surfaceStyle;
  final LiquidShape shape;
  final Color? color;
  final bool useOwnLayer;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? const Color(0x1EFFFFFF) : const Color(0x14000000);

    return GlassContainer(
      surfaceStyle: surfaceStyle,
      shape: shape,
      color: color,
      useOwnLayer: useOwnLayer,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final (int i, Widget child) in children.indexed) ...<Widget>[
            if (i > 0)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 16),
                child: Container(height: 0.5, color: dividerColor),
              ),
            child,
          ],
        ],
      ),
    );
  }
}

/// Inset-grouped list row supporting tap feedback, accessibility checked
/// state, and iOS 26 edit-mode delete badge + confirmation pill via
/// [GlassEditScope].
final class GlassListTile extends StatefulWidget {
  const GlassListTile({
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.semanticsChecked,
    this.canDelete = false,
    this.onDelete,
    this.padding = const EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 12),
    super.key,
  });

  /// Subtle trailing disclosure chevron matching iOS grouped rows.
  static const Widget chevron = Icon(
    CupertinoIcons.chevron_forward,
    size: 15,
    color: Color(0xFF8E8E93),
  );

  final Widget? leading;
  final Widget? title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool? semanticsChecked;
  final bool canDelete;
  final VoidCallback? onDelete;
  final EdgeInsetsGeometry padding;

  @override
  State<GlassListTile> createState() => _GlassListTileState();
}

final class _GlassListTileState extends State<GlassListTile> {
  bool _confirmingDelete = false;
  bool _pressed = false;
  bool _wasEditing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool isEditing = GlassEditScope.maybeOf(context)?.isEditing ?? false;
    if (_wasEditing && !isEditing && _confirmingDelete) {
      _confirmingDelete = false;
    }
    _wasEditing = isEditing;
  }

  @override
  Widget build(BuildContext context) {
    final GlassEditController? editController = GlassEditScope.maybeOf(context);
    final bool showDeleteBadge = widget.canDelete && (editController?.isEditing ?? false);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final destructive = isDark ? const Color(0xFFFF453A) : const Color(0xFFD70015);
    final pressOverlay = isDark ? const Color(0x14FFFFFF) : const Color(0x0A000000);
    final bool interactive = widget.onTap != null && !showDeleteBadge;

    Widget rowContent = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      color: _pressed && interactive ? pressOverlay : const Color(0x00000000),
      padding: widget.padding,
      child: Row(
        children: <Widget>[
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: showDeleteBadge
                ? Padding(
                    padding: const EdgeInsetsDirectional.only(end: 12),
                    child: Semantics(
                      button: true,
                      label: 'Delete',
                      excludeSemantics: true,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _confirmingDelete = !_confirmingDelete),
                          child: SizedBox.square(
                            dimension: 28,
                            child: Center(
                              child: Icon(
                                CupertinoIcons.minus_circle_fill,
                                size: 22,
                                color: destructive,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          if (widget.leading != null) ...<Widget>[
            widget.leading!,
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (widget.title != null) widget.title!,
                if (widget.subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  widget.subtitle!,
                ],
              ],
            ),
          ),
          if (showDeleteBadge && _confirmingDelete) ...<Widget>[
            const SizedBox(width: 10),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  setState(() => _confirmingDelete = false);
                  widget.onDelete?.call();
                },
                child: Container(
                  padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 6),
                  decoration: ShapeDecoration(
                    color: destructive,
                    shape: const LiquidRoundedSuperellipse(borderRadius: 14),
                  ),
                  child: const Text(
                    'Delete',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFFFFFFF),
                    ),
                  ),
                ),
              ),
            ),
          ] else if (widget.trailing != null) ...<Widget>[
            const SizedBox(width: 12),
            widget.trailing!,
          ],
        ],
      ),
    );

    if (interactive) {
      rowContent = MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: () {
            setState(() => _pressed = false);
            widget.onTap?.call();
          },
          child: rowContent,
        ),
      );
    }

    return Semantics(
      checked: widget.semanticsChecked,
      button: interactive ? true : null,
      child: rowContent,
    );
  }
}
