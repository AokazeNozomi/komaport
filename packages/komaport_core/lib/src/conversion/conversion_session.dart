import 'package:komaport_core/src/common/convertable.dart';
import 'package:komaport_core/src/conversion/conversion_journal.dart';
import 'package:komaport_core/src/conversion/selection_port.dart';
import 'package:komaport_core/src/conversion/source_language_policy.dart';
import 'package:komaport_core/src/conversion/source_rating_policy.dart';
import 'package:source_runtime/source_contracts.dart';

/// The collaborators of one conversion run: user decisions, journal, policies,
/// and progress reporting.
final class ConversionSession {
  const ConversionSession({
    required this.selection,
    this.onProgress = _noProgress,
    this.journalStore,
    this.ratingPolicy = const SourceRatingPolicy(),
    this.languagePolicy,
    this.settingsFor = defaultExtensionSettings,
    this.onResume,
    this.onDecoded,
  });

  final SelectionPort selection;
  final void Function(int current, int total, String message) onProgress;
  final JournalStore? journalStore;
  final SourceRatingPolicy ratingPolicy;
  final SourceLanguagePolicy? languagePolicy;
  final ExtensionSettingsResolver settingsFor;
  final void Function(int decisions)? onResume;
  final void Function(ConvertableBackup input)? onDecoded;

  static void _noProgress(int current, int total, String message) {}
}
