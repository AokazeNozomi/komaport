// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/components/koma_workspace_shell.dart';
import 'package:komaport_ui/src/glass/glass_container.dart';
import 'package:komaport_ui/src/glass/glass_overlays.dart';
import 'package:komaport_ui/src/glass/glass_theme.dart';
import 'package:komaport_ui/src/theme/koma_theme.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Presents modal content according to Apple iOS 27 / iPadOS 27 / macOS 27
/// Human Interface Guidelines:
/// - **Compact (`width < 840pt`, iPhone):** native [GlassModalSheet.show] with
///   solid elevated sheet surface (`GlassSurfaceStyle.solid`), drag indicator,
///   and interactive detents.
/// - **Regular / Desktop (`width >= 840pt`, iPad & macOS/Windows/Linux):**
///   centered Apple Form Sheet (`GlassContainer.card` with
///   `GlassSurfaceStyle.solid`, `28pt` superellipse, hairline rim, and ambient
///   elevation shadow) with dismissible backdrop and no mobile drag handle.
///
/// Using [GlassSurfaceStyle.solid] for the sheet canvas avoids background text
/// bleed-through behind grouped section headers and ensures interactive glass
/// controls inside the sheet (`GlassSegmentedControl`, `GlassSwitch`,
/// `GlassSearchBar`) retain full visual fidelity with zero glass-on-glass
/// stacking.
Future<T?> showKomaAdaptiveSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double compactHalfSize = 0.7,
  double desktopMaxWidth = 540,
  double desktopMaxHeight = 620,
}) {
  final bool isCompact = MediaQuery.sizeOf(context).width < KomaWorkspaceShell.desktopBreakpoint;

  if (isCompact) {
    return GlassModalSheet.show<T>(
      context: context,
      halfSize: compactHalfSize,
      expandedColor: KomaPalette.light().sheetBackground,
      expandedDarkColor: KomaPalette.dark().sheetBackground,
      builder: builder,
    );
  }

  return showCupertinoDialog<T>(
    context: context,
    barrierDismissible: true,
    builder: (BuildContext dialogContext) {
      final KomaPalette dp = KomaPalette.of(dialogContext);
      final shape = LiquidRoundedSuperellipse(
        borderRadius: 28,
        side: BorderSide(color: dp.hairline),
      );
      return Center(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: desktopMaxWidth, maxHeight: desktopMaxHeight),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: shape,
                shadows: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dp.isDark ? 0.55 : 0.18),
                    blurRadius: 42,
                    offset: const Offset(0, 18),
                  ),
                ],
              ),
              child: GlassContainer.card(
                surfaceStyle: GlassSurfaceStyle.solid,
                color: dp.sheetBackground,
                shape: shape,
                padding: EdgeInsetsDirectional.zero,
                child: Material(
                  type: MaterialType.transparency,
                  child: builder(dialogContext),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
