// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/features/settings/settings_controller.dart';
import 'package:komaport_ui/komaport_ui.dart';

/// Apple Liquid Glass settings modal sheet presented via [GlassModalSheet.show]
/// with solid inset-grouped sections, [GlassSegmentedControl] for appearance,
/// and [GlassSwitch] for content policy.
final class SettingsSheet extends ConsumerWidget {
  const SettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return GlassModalSheet.show<void>(
      context: context,
      halfSize: 0.68,
      expandedColor: p.backdropMid,
      expandedDarkColor: p.backdropMid,
      builder: (BuildContext context) => const SettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final KomaPalette p = KomaPalette.of(context);
    final AppSettings settings = ref.watch(settingsControllerProvider);
    final SettingsController controller = ref.read(settingsControllerProvider.notifier);

    return Material(
      type: MaterialType.transparency,
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 16, 10),
                child: Row(
                  children: <Widget>[
                    Text('Settings', style: Theme.of(context).textTheme.titleLarge),
                    const Spacer(),
                    GlassIconButton(
                      surfaceStyle: GlassSurfaceStyle.solid,
                      color: p.sidebarSelection,
                      size: 36,
                      iconSize: 16,
                      semanticLabel: 'Close',
                      icon: KomaIcon(KomaGlyph.close, size: 16, color: p.labelPrimary),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 18, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const KomaSectionHeader(title: 'Appearance', padding: EdgeInsetsDirectional.fromSTEB(4, 4, 4, 8)),
                      GlassGroupedSection(
                        surfaceStyle: GlassSurfaceStyle.solid,
                        shape: komaSectionShape,
                        color: p.surface,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsetsDirectional.all(14),
                            child: GlassSegmentedControl(
                              useOwnLayer: true,
                              selectedIndex: settings.theme.index,
                              segments: const <GlassSegment>[
                                GlassSegment(label: 'System'),
                                GlassSegment(label: 'Light'),
                                GlassSegment(label: 'Dark'),
                              ],
                              onSegmentSelected: (int index) => controller.setTheme(ThemePreference.values[index]),
                            ),
                          ),
                        ],
                      ),
                      const KomaSectionHeader(
                        title: 'Content Policy',
                        padding: EdgeInsetsDirectional.fromSTEB(4, 18, 4, 8),
                      ),
                      GlassGroupedSection(
                        surfaceStyle: GlassSurfaceStyle.solid,
                        shape: komaSectionShape,
                        color: p.surface,
                        children: <Widget>[
                          GlassListTile(
                            title: Text(
                              'Show adult sources',
                              style: TextStyle(color: p.labelPrimary, fontWeight: FontWeight.w500),
                            ),
                            subtitle: Text(
                              'Confirm you are of legal age to list NSFW and unrated extensions.',
                              style: TextStyle(color: p.labelSecondary, fontSize: 12),
                            ),
                            trailing: GlassSwitch(
                              useOwnLayer: true,
                              value: settings.adultContentConfirmed,
                              onChanged: controller.setAdultContentConfirmed,
                            ),
                          ),
                        ],
                      ),
                      const KomaSectionHeader(title: 'About', padding: EdgeInsetsDirectional.fromSTEB(4, 18, 4, 8)),
                      GlassGroupedSection(
                        surfaceStyle: GlassSurfaceStyle.solid,
                        shape: komaSectionShape,
                        color: p.surface,
                        children: <Widget>[
                          GlassListTile(
                            title: Text('KomaPort', style: TextStyle(color: p.labelPrimary)),
                            trailing: Text(
                              '0.1.0',
                              style: TextStyle(
                                fontSize: 14,
                                color: p.labelSecondary,
                                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          GlassListTile(
                            title: Text('Extension Runtime', style: TextStyle(color: p.labelPrimary)),
                            trailing: Text('Unisource', style: TextStyle(fontSize: 14, color: p.labelSecondary)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
