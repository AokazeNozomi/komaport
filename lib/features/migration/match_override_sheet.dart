// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:komaport/features/migration/migration_controller.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:komaport_ui/komaport_ui.dart';

/// Modal sheet for searching across active destination extensions to override
/// or skip an individual title's match.
final class MatchOverrideSheet extends HookWidget {
  const MatchOverrideSheet({
    required this.item,
    required this.onSearch,
    required this.onPicked,
    required this.onSkip,
    super.key,
  });

  final ReviewMatchItem item;
  final Future<List<PluginSearchResult>> Function(String query) onSearch;
  final ValueChanged<PluginSearchResult> onPicked;
  final VoidCallback onSkip;

  static Future<void> show(
    BuildContext context, {
    required ReviewMatchItem item,
    required Future<List<PluginSearchResult>> Function(String query) onSearch,
    required ValueChanged<PluginSearchResult> onPicked,
    required VoidCallback onSkip,
  }) {
    final KomaPalette p = KomaPalette.of(context);
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: p.isDark ? 0.56 : 0.28),
      builder: (BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(20),
            child: MatchOverrideSheet(
              item: item,
              onSearch: onSearch,
              onPicked: onPicked,
              onSkip: onSkip,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final TextEditingController queryController = useTextEditingController(text: item.sourceManga.details.title);
    final ValueNotifier<List<PluginSearchResult>> results = useState<List<PluginSearchResult>>(item.candidates);
    final ValueNotifier<bool> searching = useState<bool>(false);

    Future<void> runSearch() async {
      searching.value = true;
      try {
        results.value = await onSearch(queryController.text);
      } finally {
        searching.value = false;
      }
    }

    return Material(
      color: Colors.transparent,
      child: ClipRRect(
        borderRadius: BorderRadiusDirectional.circular(28),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.backdropMid,
            borderRadius: BorderRadiusDirectional.circular(28),
            border: komaBorder(p.hairline, width: 1),
          ),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 12, 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        item.sourceManga.details.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    KomaTextAction(
                      label: 'Skip title',
                      muted: true,
                      onPressed: () {
                        onSkip();
                        Navigator.of(context).pop();
                      },
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: KomaIcon(KomaGlyph.close, size: 17, color: p.labelSecondary),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 18, 12),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: GlassTextField(
                        useOwnLayer: true,
                        controller: queryController,
                        placeholder: 'Search destination extensions',
                        prefixIcon: KomaIcon(KomaGlyph.search, size: 16, color: p.labelTertiary),
                        onSubmitted: (_) => runSearch(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    KomaSecondaryButton(
                      label: searching.value ? 'Searching…' : 'Search',
                      onPressed: searching.value ? null : runSearch,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: results.value.isEmpty
                    ? Center(
                        child: Text(
                          'No candidates found. Try a shorter title.',
                          style: TextStyle(color: p.labelSecondary),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 18, 18),
                        children: <Widget>[
                          GlassGroupedSection(
                            surfaceStyle: GlassSurfaceStyle.solid,
                            shape: komaSectionShape,
                            color: p.surface,
                            children: <Widget>[
                              for (final PluginSearchResult hit in results.value)
                                GlassListTile(
                                  onTap: () {
                                    onPicked(hit);
                                    Navigator.of(context).pop();
                                  },
                                  leading: KomaCover(title: hit.title, imageUrl: hit.coverUrl),
                                  title: Text(
                                    hit.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: p.labelPrimary, fontWeight: FontWeight.w500),
                                  ),
                                  subtitle: Text(
                                    hit.pluginSourceName ?? hit.pluginSourceId,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: p.labelSecondary, fontSize: 12),
                                  ),
                                  trailing: KomaCheckmark(
                                    selected: item.selectedMatch?.ref == hit.ref,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
