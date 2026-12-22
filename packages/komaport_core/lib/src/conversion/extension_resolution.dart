import 'package:komaport_core/src/conversion/extension_settings.dart';
import 'package:komaport_core/src/conversion/selection_port.dart';
import 'package:source_runtime/source_contracts.dart';

/// How a host answers a [SourceSelectionRequest] from the user's named
/// extensions and sources.
sealed class ExtensionResolution {
  const ExtensionResolution({this.unmatched = const <String>{}});

  final Set<String> unmatched;
}

final class Picked extends ExtensionResolution {
  const Picked(this.extensions, {super.unmatched});

  final List<UnisourceCatalogEntry> extensions;
}

final class NeedsUser extends ExtensionResolution {
  const NeedsUser({super.unmatched});
}

enum ExtensionResolutionFailure {
  nothingOffered,
  sourcesNotHosted,
  extensionsNotFound,
  nothingNamed,
}

final class Fail extends ExtensionResolution {
  const Fail(this.reason, {super.unmatched});

  final ExtensionResolutionFailure reason;
}

ExtensionResolution resolveExtensions(
  SourceSelectionRequest request, {
  required Set<String> extensionIds,
  required Set<String> sourceIds,
  required bool canAskUser,
}) {
  final List<UnisourceCatalogEntry> offered = request.available;
  if (offered.isEmpty) return const Fail(ExtensionResolutionFailure.nothingOffered);
  if (extensionIds.isEmpty && sourceIds.isEmpty && request.previousSelection.isNotEmpty) {
    return Picked(request.previousSelection);
  }
  if (extensionIds.isEmpty && sourceIds.isNotEmpty) {
    final List<UnisourceCatalogEntry> hosting = offered
        .where((UnisourceCatalogEntry e) => sourceIds.any((String id) => entryHostsSource(e, id)))
        .toList();
    return hosting.isEmpty ? const Fail(ExtensionResolutionFailure.sourcesNotHosted) : Picked(hosting);
  }
  if (extensionIds.isNotEmpty) {
    final List<UnisourceCatalogEntry> matched = offered
        .where((UnisourceCatalogEntry e) => extensionIds.contains(e.id))
        .toList();
    final Set<String> unmatched = extensionIds.difference(matched.map((UnisourceCatalogEntry e) => e.id).toSet());
    if (matched.isNotEmpty) return Picked(matched, unmatched: unmatched);
    return canAskUser
        ? NeedsUser(unmatched: unmatched)
        : Fail(ExtensionResolutionFailure.extensionsNotFound, unmatched: unmatched);
  }
  return canAskUser ? const NeedsUser() : const Fail(ExtensionResolutionFailure.nothingNamed);
}
