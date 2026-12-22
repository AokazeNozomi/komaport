// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/components/koma_backdrop.dart';
import 'package:komaport_ui/src/icons/koma_icon.dart';
import 'package:komaport_ui/src/theme/koma_border.dart';
import 'package:komaport_ui/src/theme/koma_theme.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// One top-level destination in KomaPort's workspace shell.
@immutable
final class KomaDestination {
  const KomaDestination({
    required this.id,
    required this.label,
    required this.glyph,
    this.count,
    this.badgeDot = false,
  });

  final String id;
  final String label;
  final KomaGlyph glyph;
  final int? count;
  final bool badgeDot;
}

/// Adaptive Monochrome Liquid Glass workspace shell modeled directly on
/// LockBox's `WorkspaceView` and `VaultSidebar`:
/// - `width >= 840pt`: Collapsible floating `28pt`-superellipse smoked-crystal
///   sidebar (`248pt` wide, inset `14pt`) with top-left combined
///   `[sidebar | gear]` `40pt` glass capsule pill, optional top-right `+`
///   action, bold `25pt` `KomaPort` title, and monochrome `44pt` capsule
///   destination rows with tabular counts and zero footer clutter.
/// - `width < 840pt`: Clean compact header with settings button and a floating
///   bottom Liquid Glass capsule dock.
final class KomaWorkspaceShell extends StatefulWidget {
  const KomaWorkspaceShell({
    required this.title,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onSettingsPressed,
    required this.body,
    this.onQuickActionPressed,
    this.quickActionTooltip,
    this.floatingBottomOverlay,
    super.key,
  });

  static const double desktopBreakpoint = 840;

  final String title;
  final List<KomaDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onSettingsPressed;
  final VoidCallback? onQuickActionPressed;
  final String? quickActionTooltip;
  final Widget body;
  final Widget? floatingBottomOverlay;

  @override
  State<KomaWorkspaceShell> createState() => _KomaWorkspaceShellState();
}

final class _KomaWorkspaceShellState extends State<KomaWorkspaceShell> {
  bool _sidebarOpen = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: KomaBackdrop(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isDesktop = constraints.maxWidth >= KomaWorkspaceShell.desktopBreakpoint;
            return isDesktop ? _buildDesktop(context) : _buildCompact(context);
          },
        ),
      ),
    );
  }

  Widget _buildDesktop(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);

    return SafeArea(
      bottom: false,
      child: Stack(
        children: <Widget>[
          Row(
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                width: _sidebarOpen ? 276 : 0,
                child: _sidebarOpen
                    ? Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 14),
                        child: _KomaFloatingSidebar(
                          title: widget.title,
                          destinations: widget.destinations,
                          selectedIndex: widget.selectedIndex,
                          onDestinationSelected: widget.onDestinationSelected,
                          onToggleSidebar: () => setState(() => _sidebarOpen = false),
                          onSettingsPressed: widget.onSettingsPressed,
                          onQuickActionPressed: widget.onQuickActionPressed,
                          quickActionTooltip: widget.quickActionTooltip,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(_sidebarOpen ? 8 : 24, 14, 24, 0),
                  child: widget.body,
                ),
              ),
            ],
          ),
          if (!_sidebarOpen)
            PositionedDirectional(
              top: 18,
              start: 18,
              child: _KomaTopUtilityPill(
                palette: p,
                onToggleSidebar: () => setState(() => _sidebarOpen = true),
                onSettingsPressed: widget.onSettingsPressed,
              ),
            ),
          if (widget.floatingBottomOverlay != null)
            PositionedDirectional(
              start: _sidebarOpen ? 276 : 0,
              end: 0,
              bottom: 20,
              child: Center(child: widget.floatingBottomOverlay),
            ),
        ],
      ),
    );
  }

  Widget _buildCompact(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return SafeArea(
      bottom: false,
      child: Stack(
        children: <Widget>[
          Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 14, 6),
                child: Row(
                  children: <Widget>[
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.45,
                        color: p.labelPrimary,
                      ),
                    ),
                    const Spacer(),
                    if (widget.onQuickActionPressed != null) ...<Widget>[
                      _KomaCircleIconButton(
                        glyph: KomaGlyph.plus,
                        tooltip: widget.quickActionTooltip ?? 'Open backup',
                        onPressed: widget.onQuickActionPressed!,
                      ),
                      const SizedBox(width: 8),
                    ],
                    _KomaCircleIconButton(
                      glyph: KomaGlyph.gear,
                      tooltip: 'Settings',
                      onPressed: widget.onSettingsPressed,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 14, 88),
                  child: widget.body,
                ),
              ),
            ],
          ),
          if (widget.floatingBottomOverlay != null)
            PositionedDirectional(
              start: 16,
              end: 16,
              bottom: 84,
              child: Center(child: widget.floatingBottomOverlay),
            ),
          PositionedDirectional(
            start: 16,
            end: 16,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 14),
                child: Center(
                  child: _KomaCompactDock(
                    destinations: widget.destinations,
                    selectedIndex: widget.selectedIndex,
                    onDestinationSelected: widget.onDestinationSelected,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _KomaFloatingSidebar extends StatelessWidget {
  const _KomaFloatingSidebar({
    required this.title,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onToggleSidebar,
    required this.onSettingsPressed,
    this.onQuickActionPressed,
    this.quickActionTooltip,
  });

  final String title;
  final List<KomaDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onToggleSidebar;
  final VoidCallback onSettingsPressed;
  final VoidCallback? onQuickActionPressed;
  final String? quickActionTooltip;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return GlassContainer(
      useOwnLayer: true,
      width: 248,
      shape: const LiquidRoundedSuperellipse(borderRadius: 28),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 16),
      settings: LiquidGlassSettings(
        thickness: 24,
        blur: 16,
        glassColor: p.sidebarTint,
        lightIntensity: p.isDark ? 0.45 : 0.85,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _KomaTopUtilityPill(
                palette: p,
                onToggleSidebar: onToggleSidebar,
                onSettingsPressed: onSettingsPressed,
              ),
              const Spacer(),
              if (onQuickActionPressed != null)
                _KomaCircleIconButton(
                  glyph: KomaGlyph.plus,
                  tooltip: quickActionTooltip ?? 'Open backup',
                  onPressed: onQuickActionPressed!,
                ),
            ],
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 6),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.55,
                color: p.labelPrimary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final (int i, KomaDestination dest) in destinations.indexed) ...<Widget>[
            _KomaSidebarRow(
              destination: dest,
              selected: i == selectedIndex,
              onTap: () => onDestinationSelected(i),
            ),
            const SizedBox(height: 4),
          ],
          const Spacer(),
        ],
      ),
    );
  }
}

final class _KomaTopUtilityPill extends StatelessWidget {
  const _KomaTopUtilityPill({
    required this.palette,
    required this.onToggleSidebar,
    required this.onSettingsPressed,
  });

  final KomaPalette palette;
  final VoidCallback onToggleSidebar;
  final VoidCallback onSettingsPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: palette.sidebarSelection,
        borderRadius: BorderRadiusDirectional.circular(20),
        border: komaBorder(palette.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Tooltip(
            message: 'Toggle sidebar',
            child: InkWell(
              borderRadius: const BorderRadiusDirectional.horizontal(start: Radius.circular(20)).resolve(
                Directionality.of(context),
              ),
              onTap: onToggleSidebar,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(child: KomaIcon(KomaGlyph.sidebarLeft, size: 17, color: palette.labelPrimary)),
              ),
            ),
          ),
          Container(width: 0.75, height: 18, color: palette.hairline),
          Tooltip(
            message: 'Settings',
            child: InkWell(
              borderRadius: const BorderRadiusDirectional.horizontal(end: Radius.circular(20)).resolve(
                Directionality.of(context),
              ),
              onTap: onSettingsPressed,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(child: KomaIcon(KomaGlyph.gear, size: 17, color: palette.labelPrimary)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _KomaCircleIconButton extends StatelessWidget {
  const _KomaCircleIconButton({
    required this.glyph,
    required this.tooltip,
    required this.onPressed,
  });

  final KomaGlyph glyph;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadiusDirectional.circular(20).resolve(Directionality.of(context)),
        onTap: onPressed,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: p.sidebarSelection,
            shape: BoxShape.circle,
            border: komaBorder(p.hairline),
          ),
          child: Center(child: KomaIcon(glyph, size: 17, color: p.labelPrimary)),
        ),
      ),
    );
  }
}

final class _KomaSidebarRow extends StatelessWidget {
  const _KomaSidebarRow({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final KomaDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadiusDirectional.circular(22).resolve(Directionality.of(context)),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          height: 44,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? p.sidebarSelection : Colors.transparent,
            borderRadius: BorderRadiusDirectional.circular(22),
          ),
          child: Row(
            children: <Widget>[
              KomaIcon(
                destination.glyph,
                size: 18,
                color: selected ? p.labelPrimary : p.labelSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    letterSpacing: -0.15,
                    color: selected ? p.labelPrimary : p.labelSecondary,
                  ),
                ),
              ),
              if (destination.badgeDot)
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                ),
              if (destination.count != null)
                Text(
                  '${destination.count}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: p.labelTertiary,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _KomaCompactDock extends StatelessWidget {
  const _KomaCompactDock({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final List<KomaDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return GlassContainer(
      useOwnLayer: true,
      height: 58,
      shape: const LiquidRoundedSuperellipse(borderRadius: 29),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 6, vertical: 5),
      settings: LiquidGlassSettings(
        thickness: 22,
        blur: 16,
        glassColor: p.sidebarTint,
        lightIntensity: p.isDark ? 0.5 : 0.85,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final (int i, KomaDestination dest) in destinations.indexed)
            _KomaDockItem(
              destination: dest,
              selected: i == selectedIndex,
              onTap: () => onDestinationSelected(i),
            ),
        ],
      ),
    );
  }
}

final class _KomaDockItem extends StatelessWidget {
  const _KomaDockItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final KomaDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadiusDirectional.circular(24).resolve(Directionality.of(context)),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? p.sidebarSelection : Colors.transparent,
            borderRadius: BorderRadiusDirectional.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  KomaIcon(
                    destination.glyph,
                    size: 18,
                    color: selected ? p.labelPrimary : p.labelSecondary,
                  ),
                  if (destination.badgeDot)
                    PositionedDirectional(
                      top: -2,
                      end: -4,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                destination.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? p.labelPrimary : p.labelSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
