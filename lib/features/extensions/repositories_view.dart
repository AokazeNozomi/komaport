// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/features/extensions/extension_library_store.dart';
import 'package:komaport/features/extensions/extensions_controller.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:komaport_ui/komaport_ui.dart';

/// App-wide extension repository management built with native Apple Liquid
/// Glass widgets ([GlassEditScope], [GlassEditButton], [GlassListTile]
/// `canDelete`/`onDelete`, [GlassSegmentedControl], [GlassTextField],
/// [GlassIconButton]).
final class RepositoriesView extends HookConsumerWidget {
  const RepositoriesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final KomaPalette p = KomaPalette.of(context);
    final ExtensionLibraryState library = ref.watch(extensionsControllerProvider);
    final ExtensionsController controller = ref.read(extensionsControllerProvider.notifier);

    final ValueNotifier<SourceEcosystem> activeEcosystem = useState<SourceEcosystem>(SourceEcosystem.aidoku);
    final GlassEditController editController = useMemoized(GlassEditController.new);
    useEffect(() => editController.dispose, <Object>[editController]);
    final TextEditingController urlController = useTextEditingController();

    final SourceEcosystem eco = activeEcosystem.value;
    final List<String> repos = library.repositoriesFor(eco);

    Future<void> submitUrl() async {
      final String text = urlController.text.trim();
      if (text.isEmpty) return;
      urlController.clear();
      await controller.addRepository(eco, text);
    }

    return GlassEditScope(
      controller: editController,
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 0, 112),
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text('Repositories', style: Theme.of(context).textTheme.headlineMedium),
                  ),
                  if (repos.isNotEmpty) ...<Widget>[
                    const GlassEditButton(),
                    const SizedBox(width: 8),
                    GlassIconButton(
                      useOwnLayer: true,
                      size: 44,
                      iconSize: 18,
                      semanticLabel: 'Refresh repositories',
                      icon: KomaIcon(KomaGlyph.refresh, size: 17, color: p.labelPrimary),
                      onPressed: library.busyMessage == null ? () => controller.refreshCatalog(eco) : null,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              GlassSegmentedControl(
                useOwnLayer: true,
                selectedIndex: eco.index,
                segments: const <GlassSegment>[
                  GlassSegment(label: 'Aidoku'),
                  GlassSegment(label: 'Paperback'),
                  GlassSegment(label: 'Tachiyomi'),
                ],
                onSegmentSelected: (int index) {
                  activeEcosystem.value = SourceEcosystem.values[index];
                  editController.stopEditing();
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GlassTextField(
                      useOwnLayer: true,
                      controller: urlController,
                      placeholder: _placeholderFor(eco),
                      keyboardType: TextInputType.url,
                      onSubmitted: (_) => submitUrl(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  KomaPrimaryButton(
                    label: 'Add',
                    height: 44,
                    padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
                    onPressed: library.busyMessage == null ? submitUrl : null,
                  ),
                ],
              ),
              if (library.errorMessage != null) ...<Widget>[
                const SizedBox(height: 12),
                GlassGroupedSection(
                  surfaceStyle: GlassSurfaceStyle.solid,
                  shape: komaSectionShape,
                  color: p.surface,
                  children: <Widget>[
                    GlassListTile(
                      leading: KomaIcon(KomaGlyph.warning, size: 18, color: p.warning),
                      title: Text(library.errorMessage!, style: TextStyle(color: p.labelPrimary, fontSize: 13)),
                    ),
                  ],
                ),
              ],
              KomaSectionHeader(title: 'Saved Repositories', count: repos.length),
              if (repos.isEmpty)
                GlassGroupedSection(
                  surfaceStyle: GlassSurfaceStyle.solid,
                  shape: komaSectionShape,
                  color: p.surface,
                  children: <Widget>[
                    GlassListTile(
                      title: Text('No repositories added', style: TextStyle(color: p.labelSecondary)),
                      subtitle: Text(
                        'KomaPort never bundles third-party repositories. Paste a repository URL above to add one.',
                        style: TextStyle(color: p.labelTertiary, fontSize: 12),
                      ),
                    ),
                  ],
                )
              else
                GlassGroupedSection(
                  surfaceStyle: GlassSurfaceStyle.solid,
                  shape: komaSectionShape,
                  color: p.surface,
                  children: <Widget>[
                    for (final String url in repos)
                      GlassListTile(
                        key: ValueKey<String>('repo_${eco.name}_$url'),
                        leading: KomaIcon(KomaGlyph.repositories, size: 18, color: p.labelSecondary),
                        title: Text(
                          Uri.tryParse(url)?.host ?? url,
                          style: TextStyle(color: p.labelPrimary, fontWeight: FontWeight.w500),
                        ),
                        subtitle: Text(
                          url,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.labelSecondary, fontSize: 12),
                        ),
                        canDelete: true,
                        onDelete: () => controller.removeRepository(eco, url),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _placeholderFor(SourceEcosystem eco) => switch (eco) {
    SourceEcosystem.aidoku => 'https://example.org/index.min.json',
    SourceEcosystem.paperback => 'https://example.org/0.9',
    SourceEcosystem.tachi => 'https://example.org/repo.json',
  };
}
