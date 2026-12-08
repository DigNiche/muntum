/// Presentation data for an editor pick, independent of its future API source.
class EditorPickData {
  /// Creates a pick without requiring a server model or image request.
  const EditorPickData({
    required this.id,
    required this.title,
    required this.programCount,
    this.detailTitle,
    this.description = '',
    this.programs = const [],
  });

  /// The stable identity used by lists and navigation.
  final String id;

  /// The cover's headline, including the authored line break.
  final String title;

  /// The cover's displayed count, preserved separately from preview rows.
  final int programCount;

  /// The detail headline when its design copy differs from the cover.
  final String? detailTitle;

  /// The introduction below the detail cover.
  final String description;

  /// The programs supplied for this pick's detail.
  final List<FeedProgramData> programs;
}

/// The program summary shared by feed notes and editor-pick details.
class FeedProgramData {
  /// Creates a read-only program summary.
  const FeedProgramData({
    required this.title,
    required this.venue,
    this.dateText = '',
  });

  /// The displayed program name.
  final String title;

  /// The displayed venue name.
  final String venue;

  /// The already-formatted period; no date contract is assumed yet.
  final String dateText;
}

/// Read-only curator content supplied to the feed card.
class CuratorFeedPostData {
  /// Creates a note without introducing profile, like, or program actions.
  const CuratorFeedPostData({
    required this.id,
    required this.author,
    required this.dateText,
    required this.title,
    required this.body,
    required this.program,
    required this.likeCount,
    this.isLiked = false,
    this.photoCount = 0,
  });

  /// The stable identity used by the feed list.
  final String id;

  /// The curator's displayed name.
  final String author;

  /// The authored publication-date label.
  final String dateText;

  /// The note's headline.
  final String title;

  /// The note's text, truncated by the card rather than by the data source.
  final String body;

  /// The linked-program appearance; it is not interactive in this preview.
  final FeedProgramData program;

  /// The static displayed number of likes.
  final int likeCount;

  /// Whether the design shows a filled heart.
  final bool isLiked;

  /// The number of empty photo slots reserved by the design.
  final int photoCount;
}
