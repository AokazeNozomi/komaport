// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/features/extensions/extension_library_store.dart';
import 'package:komaport/features/extensions/extensions_controller.dart';
import 'package:komaport/features/extensions/extensions_view.dart';
import 'package:komaport/features/extensions/repositories_view.dart';
import 'package:komaport/features/migration/migrate_view.dart';
import 'package:komaport/features/migration/migration_controller.dart';
import 'package:komaport/features/settings/settings_view.dart';
import 'package:komaport_ui/komaport_ui.dart';

/// Top-level adaptive workspace shell wiring KomaPort's three primary
/// destinations (`Migrate`, `Extensions`, `Repositories`), Settings modal,
/// and non-blocking floating progress pill.
final class KomaPortWorkspaceView extends HookConsumerWidget {
  const KomaPortWorkspaceView({
    this.initialTab = 0,
    super.key,
  });

  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ValueNotifier<int> tabIndex = useState<int>(initialTab);
    final MigrationState migration = ref.watch(migrationControllerProvider);
    final MigrationController migrationController = ref.read(migrationControllerProvider.notifier);
    final ExtensionLibraryState library = ref.watch(extensionsControllerProvider);

    final String? busyMessage = migration.progressMessage ?? library.busyMessage;

    return KomaWorkspaceShell(
      title: 'KomaPort',
      selectedIndex: tabIndex.value,
      onDestinationSelected: (int index) => tabIndex.value = index,
      onSettingsPressed: () => SettingsSheet.show(context),
      onQuickActionPressed: () {
        tabIndex.value = 0;
        migrationController.pickBackupFile();
      },
      quickActionTooltip: 'Open backup',
      destinations: <KomaDestination>[
        KomaDestination(
          id: 'migrate',
          label: 'Migrate',
          glyph: KomaGlyph.migrate,
          count: migration.libraryEntries.isEmpty ? null : migration.libraryEntries.length,
        ),
        KomaDestination(
          id: 'extensions',
          label: 'Extensions',
          glyph: KomaGlyph.extensions,
          count: library.totalInstalledCount,
          badgeDot: library.totalUpdateCount > 0,
        ),
        KomaDestination(
          id: 'repositories',
          label: 'Repositories',
          glyph: KomaGlyph.repositories,
          count: library.totalRepositoryCount,
        ),
      ],
      floatingBottomOverlay: busyMessage == null
          ? null
          : KomaFloatingProgressPill(
              message: busyMessage,
              progress: migration.progressFraction,
              onCancel: migration.isBusy ? migrationController.cancelActiveStage : null,
            ),
      body: switch (tabIndex.value) {
        0 => MigrateView(onManageExtensions: () => tabIndex.value = 1),
        1 => ExtensionsView(onManageRepositories: () => tabIndex.value = 2),
        _ => const RepositoriesView(),
      },
    );
  }
}
