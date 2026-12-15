import 'package:muntum/models/program_model.dart';
import 'package:muntum/models/curation_model.dart';
import 'package:muntum/utils/image_url.dart';

/// The editor-pick summary or detail supplied to feed and management screens.
class EditorPickData {
  /// Creates a pick without requiring a server model or image request.
  const EditorPickData({
    required this.id,
    required this.title,
    this.programCount,
    this.description = '',
    this.programs = const [],
    this.imageUrl,
    this.createdAt,
    this.updatedAt,
    this.hasDetails = true,
  });

  /// The stable identity used by lists and navigation.
  final String id;

  /// The cover's headline, including the authored line break.
  final String title;

  /// The cover's displayed count, preserved separately from preview rows.
  final int? programCount;

  final String? imageUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool hasDetails;

  /// The introduction below the detail cover.
  final String description;

  /// The programs supplied for this pick's detail.
  final List<FeedProgramData> programs;

  factory EditorPickData.fromJson(Map<String, dynamic> json) {
    final rawPrograms = json['programs'] as List?;
    final programs =
        rawPrograms
            ?.whereType<Map>()
            .map(
              (item) => FeedProgramData.fromProgram(
                ProgramModel.fromJson(Map<String, dynamic>.from(item)),
              ),
            )
            .toList() ??
        const <FeedProgramData>[];
    return EditorPickData(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      imageUrl: normalizeOptionalImageUrl(json['imageUrl']),
      programCount:
          (json['programCount'] as num?)?.toInt() ?? rawPrograms?.length,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
      programs: programs,
      hasDetails: json.containsKey('description') && rawPrograms != null,
    );
  }
}

/// The program summary shared by feed notes and editor-pick details.
class FeedProgramData {
  /// Creates a read-only program summary.
  const FeedProgramData({
    required this.title,
    required this.venue,
    this.dateText = '',
    this.source,
  });

  /// The displayed program name.
  final String title;

  /// The displayed venue name.
  final String venue;

  /// The server program's formatted period.
  final String dateText;

  /// The full API card used for program navigation and authenticated scraps.
  final ProgramModel? source;

  factory FeedProgramData.fromProgram(ProgramModel program) => FeedProgramData(
    title: program.title,
    venue: program.locationName,
    dateText: program.cardDateText,
    source: program,
  );
}

/// A public curation feed response with its linked API identities.
class CuratorFeedPostData {
  /// Creates a note from the public feed response.
  const CuratorFeedPostData({
    required this.id,
    required this.author,
    required this.dateText,
    required this.title,
    required this.body,
    required this.program,
    required this.likeCount,
    required this.source,
    this.isLiked = false,
    this.curatorId,
    this.authorRole,
    this.profileImageUrl,
    this.imageUrls = const [],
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

  /// The linked program used by the feed card and detail navigation.
  final FeedProgramData program;

  /// Preserves author, publication date, image IDs and likes for detail loading.
  final PublicCurationModel source;

  /// The server's current number of likes.
  final int likeCount;

  /// The authenticated viewer's like state.
  final bool isLiked;

  final String? curatorId;
  final String? authorRole;
  final String? profileImageUrl;
  final List<String> imageUrls;

  factory CuratorFeedPostData.fromJson(Map<String, dynamic> json) {
    final program = ProgramModel.fromJson(
      Map<String, dynamic>.from(json['program'] as Map),
    );
    final note = PublicCurationModel.fromJson({
      ...json,
      'programId': program.id,
      'content': json['contentPreview'],
    });
    return CuratorFeedPostData(
      id: note.id,
      source: note,
      author: note.curatorName,
      curatorId: note.curatorId,
      authorRole: note.curatorRole,
      profileImageUrl: note.curatorImageUrl,
      dateText: note.createdAt == null ? '' : '작성일 ${note.formattedCreatedAt}',
      title: note.tagline,
      body: note.content,
      program: FeedProgramData.fromProgram(program),
      likeCount: note.like.count,
      isLiked: note.like.liked,
      imageUrls: note.images.map((image) => image.imageUrl).toList(),
    );
  }
}
