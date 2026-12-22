import 'package:komaport_core/src/conversion/source_models.dart';
import 'package:source_runtime/source_contracts.dart';

/// A confirmed destination snapshot: fetched metadata and complete, immutable
/// chapter list bound to the durable [NativeMangaRef] it was fetched by.
final class FetchedManga {
  FetchedManga(this.snapshot)
    : details = pluginDetailsFromMetadata(snapshot.ref.mangaId, snapshot.metadata),
      chapters = List<PluginChapter>.unmodifiable(snapshot.chapters.map(PluginChapter.fromNative));

  factory FetchedManga.fromItemSnapshot(ItemSnapshot item) => FetchedManga(item.toMangaSnapshot());

  final MangaSnapshot snapshot;
  final PluginMangaDetails details;
  final List<PluginChapter> chapters;

  NativeMangaRef get ref => snapshot.ref;

  Map<String, Object?> toJson() => <String, Object?>{
    'ref': snapshot.ref.toJson(),
    'metadata': snapshot.metadata.toJson(),
    'chapters': <Map<String, Object?>>[for (final NativeChapter c in snapshot.chapters) c.toJson()],
  };

  factory FetchedManga.fromJson(Map<String, Object?> json) => FetchedManga(
    MangaSnapshot(
      ref: NativeMangaRef.fromJson(json['ref']! as Map<String, Object?>),
      metadata: MangaMetadata.fromJson(json['metadata']! as Map<String, Object?>),
      chapters: <NativeChapter>[
        for (final Object? c in json['chapters']! as List<Object?>) NativeChapter.fromJson(c! as Map<String, Object?>),
      ],
    ),
  );
}

/// Outcome of fetching a selected manga's details and chapters.
sealed class DetailsOutcome {
  const DetailsOutcome();

  factory DetailsOutcome.fromSnapshot(SourceOutcome<MangaSnapshot> outcome) => switch (outcome) {
    SourceSuccess<MangaSnapshot>(:final MangaSnapshot value) =>
      value.chapters.isEmpty ? DetailsEmpty(FetchedManga(value)) : DetailsFetched(FetchedManga(value)),
    SourceFailed<MangaSnapshot>(:final SourceFailure failure) => DetailsFailed(failure),
  };

  factory DetailsOutcome.fromItemSnapshot(SourceOutcome<ItemSnapshot> outcome) => switch (outcome) {
    SourceSuccess<ItemSnapshot>(:final ItemSnapshot value) =>
      value.units.isEmpty
          ? DetailsEmpty(FetchedManga.fromItemSnapshot(value))
          : DetailsFetched(FetchedManga.fromItemSnapshot(value)),
    SourceFailed<ItemSnapshot>(:final SourceFailure failure) => DetailsFailed(failure),
  };

  FetchedManga? get fetchedOrNull => switch (this) {
    DetailsFetched(:final FetchedManga manga) || DetailsEmpty(:final FetchedManga manga) => manga,
    DetailsFailed() => null,
  };
}

final class DetailsFetched extends DetailsOutcome {
  const DetailsFetched(this.manga);
  final FetchedManga manga;
}

final class DetailsEmpty extends DetailsOutcome {
  const DetailsEmpty(this.manga);
  final FetchedManga manga;
}

final class DetailsFailed extends DetailsOutcome {
  const DetailsFailed(this.failure);
  final SourceFailure failure;
}
