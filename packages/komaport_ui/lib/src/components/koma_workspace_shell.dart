// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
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

/// Adaptive Apple Liquid Glass workspace shell built directly on
/// `liquid_glass_widgets` (`GlassScaffold`, `GlassAppBar`, `GlassTabBar.bottom`,
/// `GlassButtonGroup.icons`, `GlassIconButton`, `GlassContainer`) with strict
/// adherence to Apple iOS 26 / macOS 26 Liquid Glass guidelines:
/// - Zero glass-on-glass stacking (solid controls inside the floating glass
///   sidebar; true refractive glass controls floating over the content canvas).
/// - `width >= 840pt`: Collapsible floating `28pt`-superellipse Liquid Glass
///   sidebar (`248pt` wide, inset `14pt`) with top-left `[sidebar | gear]`
///   controls, optional `+` open button, bold `25pt` title, and monochrome
///   `44pt` capsule destination rows. When collapsed, a refractive
///   [GlassButtonGroup.icons] floats at top-start.
/// - `width < 840pt`: [GlassScaffold] with [GlassAppBar], trailing
///   [GlassButtonGroup.icons], soft iOS 26 scroll edge fade, and a genuine
///   [GlassTabBar.bottom] with interactive jelly lens indicator.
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
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isDesktop = constraints.maxWidth >= KomaWorkspaceShell.desktopBreakpoint;
        return isDesktop ? _buildDesktop(context) : _buildCompact(context);
      },
    );
  }

  Widget _buildDesktop(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return GlassScaffold(
      background: const KomaBackdrop(child: SizedBox.expand()),
      edgeFade: false,
      bodyOverlays: <Widget>[
        if (!_sidebarOpen)
          PositionedDirectional(
            top: 18,
            start: 18,
            child: GlassButtonGroup.icons(
              useOwnLayer: true,
              showDividers: true,
              borderRadius: 22,
              iconSize: 17,
              itemPadding: const EdgeInsetsDirectional.all(10),
              items: <GlassButtonGroupItem>[
                GlassButtonGroupItem(
                  icon: KomaIcon(KomaGlyph.sidebarLeft, size: 17, color: p.labelPrimary),
                  label: 'Toggle sidebar',
                  onTap: () => setState(() => _sidebarOpen = true),
                ),
                GlassButtonGroupItem(
                  icon: KomaIcon(KomaGlyph.gear, size: 17, color: p.labelPrimary),
                  label: 'Settings',
                  onTap: widget.onSettingsPressed,
                ),
              ],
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
      body: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          bottom: false,
          child: Row(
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
        ),
      ),
    );
  }

  Widget _buildCompact(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return GlassScaffold(
      background: const KomaBackdrop(child: SizedBox.expand()),
      appBar: GlassAppBar(
        surfaceStyle: GlassAppBarSurfaceStyle.transparent,
        centerTitle: false,
        title: Text(
          widget.title,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.45,
            color: p.labelPrimary,
          ),
        ),
        actions: <Widget>[
          GlassButtonGroup.icons(
            useOwnLayer: true,
            showDividers: true,
            borderRadius: 20,
            iconSize: 17,
            itemPadding: const EdgeInsetsDirectional.all(9),
            items: <GlassButtonGroupItem>[
              if (widget.onQuickActionPressed != null)
                GlassButtonGroupItem(
                  icon: KomaIcon(KomaGlyph.plus, size: 17, color: p.labelPrimary),
                  label: widget.quickActionTooltip ?? 'Open backup',
                  onTap: widget.onQuickActionPressed,
                ),
              GlassButtonGroupItem(
                icon: KomaIcon(KomaGlyph.gear, size: 17, color: p.labelPrimary),
                label: 'Settings',
                onTap: widget.onSettingsPressed,
              ),
            ],
          ),
        ],
      ),
      bottomBar: GlassTabBar.bottom(
        selectedIndex: widget.selectedIndex,
        onTabSelected: widget.onDestinationSelected,
        selectedIconColor: p.labelPrimary,
        unselectedIconColor: p.labelSecondary,
        selectedLabelColor: p.labelPrimary,
        unselectedLabelColor: p.labelSecondary,
        selectedLabelStyle: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: p.labelPrimary,
          decoration: TextDecoration.none,
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: p.labelSecondary,
          decoration: TextDecoration.none,
        ),
        tabs: <GlassTab>[
          for (final KomaDestination dest in widget.destinations)
            GlassTab(
              label: dest.label,
              icon: _KomaTabGlyph(glyph: dest.glyph, badgeDot: dest.badgeDot),
            ),
        ],
      ),
      bodyOverlays: <Widget>[
        if (widget.floatingBottomOverlay != null)
          PositionedDirectional(
            start: 16,
            end: 16,
            bottom: 92,
            child: Center(child: widget.floatingBottomOverlay),
          ),
      ],
      body: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 54, 14, 0),
            child: widget.body,
          ),
        ),
      ),
    );
  }
}

final class _KomaTabGlyph extends StatelessWidget {
  const _KomaTabGlyph({required this.glyph, required this.badgeDot});

  final KomaGlyph glyph;
  final bool badgeDot;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        KomaIcon(glyph, size: 19),
        if (badgeDot)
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
    // Strict Apple Liquid Glass HIG: the sidebar itself is the single floating
    // refractive platter (`GlassContainer`), so controls inside it use solid
    // monochrome fills rather than nested refractive glass layers.
    return GlassContainer(
      useOwnLayer: true,
      width: 248,
      shape: const LiquidRoundedSuperellipse(borderRadius: 28),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _SidebarUtilityPill(
                palette: p,
                onToggleSidebar: onToggleSidebar,
                onSettingsPressed: onSettingsPressed,
              ),
              const Spacer(),
              if (onQuickActionPressed != null)
                GlassIconButton(
                  surfaceStyle: GlassSurfaceStyle.solid,
                  color: p.sidebarSelection,
                  size: 38,
                  iconSize: 17,
                  semanticLabel: quickActionTooltip ?? 'Open backup',
                  icon: KomaIcon(KomaGlyph.plus, size: 17, color: p.labelPrimary),
                  onPressed: onQuickActionPressed,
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

/// Non-refractive monochrome pill inside the floating glass sidebar (avoids
/// glass-on-glass stacking per Apple HIG).
final class _SidebarUtilityPill extends StatelessWidget {
  const _SidebarUtilityPill({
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
      height: 38,
      decoration: BoxDecoration(
        color: palette.sidebarSelection,
        borderRadius: BorderRadiusDirectional.circular(19),
        border: komaBorder(palette.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Tooltip(
            message: 'Toggle sidebar',
            child: CupertinoButton(
              padding: EdgeInsetsDirectional.zero,
              minimumSize: const Size(38, 38),
              onPressed: onToggleSidebar,
              child: KomaIcon(KomaGlyph.sidebarLeft, size: 17, color: palette.labelPrimary),
            ),
          ),
          Container(width: 0.75, height: 16, color: palette.hairline),
          Tooltip(
            message: 'Settings',
            child: CupertinoButton(
              padding: EdgeInsetsDirectional.zero,
              minimumSize: const Size(38, 38),
              onPressed: onSettingsPressed,
              child: KomaIcon(KomaGlyph.gear, size: 17, color: palette.labelPrimary),
            ),
          ),
        ],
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
    return CupertinoButton(
      padding: EdgeInsetsDirectional.zero,
      minimumSize: const Size(0, 44),
      onPressed: onTap,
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
    );
  }
}
