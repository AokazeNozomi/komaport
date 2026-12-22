import 'package:source_runtime/source_contracts.dart';

/// Which sources a user may pick, by content rating.
///
/// Adult (NSFW) and unrated sources stay hidden until [adultContentConfirmed]
/// is enabled.
final class SourceRatingPolicy {
  const SourceRatingPolicy({this.adultContentConfirmed = false, this.maxRating});

  final bool adultContentConfirmed;
  final ContentRatingLevel? maxRating;

  bool get requestsUnconfirmedAdult => !adultContentConfirmed && _rank(maxRating ?? ContentRatingLevel.safe) >= _adult;

  ContentRatingLevel get effectiveMaxRating {
    final ContentRatingLevel ceiling = adultContentConfirmed ? ContentRatingLevel.nsfw : ContentRatingLevel.suggestive;
    final ContentRatingLevel? chosen = maxRating;
    return chosen == null || _rank(chosen) > _rank(ceiling) ? ceiling : chosen;
  }

  bool allows(ContentRatingLevel rating) => _rank(rating) <= _rank(effectiveMaxRating);

  static const int _adult = 2;

  static int _rank(ContentRatingLevel level) => switch (level) {
    ContentRatingLevel.safe => 0,
    ContentRatingLevel.suggestive => 1,
    ContentRatingLevel.nsfw || ContentRatingLevel.unknown => _adult,
  };

  ({List<UnisourceCatalogEntry> visible, int hidden}) apply(List<UnisourceCatalogEntry> entries) {
    final List<UnisourceCatalogEntry> visible = entries
        .where((UnisourceCatalogEntry e) => allows(e.contentRating))
        .toList();
    return (visible: visible, hidden: entries.length - visible.length);
  }
}
