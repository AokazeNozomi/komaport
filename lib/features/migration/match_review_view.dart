// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/features/migration/match_override_sheet.dart';
import 'package:komaport/features/migration/migration_controller.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:komaport_ui/komaport_ui.dart';

/// Tag-free match review list using native Apple Liquid Glass widgets:
/// - [GlassIconButton] back button + sapphire [KomaPrimaryButton] export CTA
/// - Solid inset-grouped [GlassGroupedSection] card with identical `48×68`
///   vertically aligned [KomaCover] thumbnails for source and target entries
/// - Zero `"Best guess"` or `"Exact match"` tags
/// - Clean per-item `Change` override ([GlassModalSheet]) and `Skip`/`Restore`
final class MatchReviewView extends ConsumerWidget {
  const MatchReviewView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final KomaPalette p = KomaPalette.of(context);
    final MigrationState migration = ref.watch(migrationControllerProvider);
    final MigrationController controller = ref.read(migrationControllerProvider.notifier);

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 840),
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 0, 112),
          children: <Widget>[
            Row(
              children: <Widget>[
                GlassIconButton(
                  useOwnLayer: true,
                  size: 40,
                  iconSize: 17,
                  semanticLabel: 'Back',
                  icon: KomaIcon(KomaGlyph.chevronLeft, size: 17, color: p.labelPrimary),
                  onPressed: controller.cancelActiveStage,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Review Matches', style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 2),
                      Text(
                        '${migration.matchedCount} matched · ${migration.unmatchedCount} unmatched · ${migration.skippedCount} skipped',
                        style: TextStyle(
                          fontSize: 13,
                          color: p.labelSecondary,
                          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                KomaPrimaryButton(
                  label: 'Export Backup',
                  height: 40,
                  padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
                  onPressed: controller.confirmMatches,
                ),
              ],
            ),
            const SizedBox(height: 16),
            GlassGroupedSection(
              surfaceStyle: GlassSurfaceStyle.solid,
              shape: komaSectionShape,
              color: p.surface,
              children: <Widget>[
                for (final (int index, ReviewMatchItem item) in migration.reviewItems.indexed)
                  _MatchReviewRow(
                    item: item,
                    onChange: () => MatchOverrideSheet.show(
                      context,
                      item: item,
                      onSearch: controller.searchOverride,
                      onPicked: (PluginSearchResult hit) => controller.overrideMatch(index, hit),
                      onSkip: () {
                        if (!item.skipped) controller.toggleSkip(index);
                      },
                    ),
                    onToggleSkip: () => controller.toggleSkip(index),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

final class _MatchReviewRow extends StatelessWidget {
  const _MatchReviewRow({
    required this.item,
    required this.onChange,
    required this.onToggleSkip,
  });

  final ReviewMatchItem item;
  final VoidCallback onChange;
  final VoidCallback onToggleSkip;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final PluginSearchResult? match = item.selectedMatch;
    final int chapterCount = item.sourceManga.chapters.length;

    return Opacity(
      opacity: item.skipped ? 0.52 : 1.0,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: <Widget>[
            KomaCover(
              title: item.sourceManga.details.title,
              imageUrl: item.sourceManga.details.coverImageUrl,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item.sourceManga.details.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.labelPrimary),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$chapterCount chapter${chapterCount == 1 ? '' : 's'}',
                    style: TextStyle(
                      fontSize: 12,
                      color: p.labelSecondary,
                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
              child: KomaIcon(KomaGlyph.chevronRight, size: 15, color: p.labelTertiary),
            ),
            KomaCover(
              title: match?.title ?? '—',
              imageUrl: match?.coverUrl,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item.skipped ? 'Skipped' : (match?.title ?? 'No match found'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: item.skipped || match == null ? p.labelSecondary : p.labelPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.skipped
                        ? 'Excluded from output'
                        : (match?.pluginSourceName ?? match?.pluginSourceId ?? 'Choose manually or skip'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: p.labelSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (!item.skipped) KomaTextAction(label: 'Change', onPressed: onChange),
            KomaTextAction(
              label: item.skipped ? 'Restore' : 'Skip',
              muted: !item.skipped,
              onPressed: onToggleSkip,
            ),
          ],
        ),
      ),
    );
  }
}
