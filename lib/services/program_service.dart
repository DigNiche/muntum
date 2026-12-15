import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/models/taste_program_card.dart';
import 'package:muntum/models/vibe_mate_recommendations.dart';
import 'package:muntum/stores/auth_state.dart';

enum ProgramSort { latest, startDate, endDate, view }

enum SortOrder { asc, desc }

extension ProgramSortApi on ProgramSort {
  String get apiValue => switch (this) {
    ProgramSort.latest => 'LATEST',
    ProgramSort.startDate => 'START_DATE',
    ProgramSort.endDate => 'END_DATE',
    ProgramSort.view => 'VIEW',
  };
}

extension SortOrderApi on SortOrder {
  String get apiValue => switch (this) {
    SortOrder.asc => 'ASC',
    SortOrder.desc => 'DESC',
  };
}

extension FilterApi on Filter {
  String? get apiChip => switch (this) {
    Filter.nowHot => null,
    Filter.free => 'FREE',
    Filter.thisWeek => 'THIS_WEEK',
    Filter.noReservation => 'NO_RESERVATION',
    Filter.exhibition ||
    Filter.show ||
    Filter.experience ||
    Filter.festival => ProgramType.fromFilter(this)?.apiValue,
  };

  String get mapApiChip => this == Filter.nowHot ? 'HOT' : apiChip!;
}

class ProgramService {
  ProgramService({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;
  final Map<String, Future<int>> _publicCurationLookups = {};

  void invalidatePublicCurationCount(String programId) {
    _publicCurationLookups.remove(programId);
  }

  Future<bool> hasPublicCuration(String programId) async =>
      await publicCurationCount(programId) > 0;

  Future<int> publicCurationCount(String programId) {
    if (programId.isEmpty) return Future.value(0);
    return _publicCurationLookups.putIfAbsent(programId, () async {
      try {
        final response = await _client.get(
          ApiEndpoints.programCurations(programId),
          queryParameters: const {'page': 0, 'size': 1},
        );
        final data = response['data'];
        if (data is! Map) return 0;
        final count = data['totalElements'];
        if (count is num && count > 0) return count.toInt();
        return data['content'] is List ? (data['content'] as List).length : 0;
      } catch (_) {
        // A transient lookup failure must not become a cached "no curation".
        _publicCurationLookups.remove(programId);
        rethrow;
      }
    });
  }

  Future<void> _enrichPublicCurationFlags(List<ProgramModel> programs) async {
    var next = 0;
    Future<void> worker() async {
      while (next < programs.length) {
        final program = programs[next++];
        try {
          program.publicCurationCount = await publicCurationCount(program.id);
          program.hasCurator = program.publicCurationCount! > 0;
        } catch (_) {
          // Keep the program visible even if the curation API is unavailable.
          program.hasCurator = false;
          program.publicCurationCount = null;
        }
      }
    }

    await Future.wait(
      List.generate(programs.length < 6 ? programs.length : 6, (_) => worker()),
    );
  }

  Future<PageResponse<ProgramModel>> fetchRelatedPrograms(
    String programId, {
    int page = 0,
    int size = 3,
    bool enrichCurations = true,
  }) async {
    final response = await _client.get(
      ApiEndpoints.relatedPrograms(programId),
      queryParameters: {'page': page, 'size': size},
    );
    final relatedPage = ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, ProgramModel.fromJson),
    ).data;
    if (enrichCurations) {
      await _enrichPublicCurationFlags(relatedPage.content);
    }
    return relatedPage;
  }

  /// Display the related API's first page as returned by the backend.
  /// The backend owns keyword and availability selection for this section.
  Future<List<ProgramModel>> fetchSameKeywordPrograms(
    ProgramModel source, {
    int size = 3,
  }) async {
    if (source.id.isEmpty) return const [];
    final related = await fetchRelatedPrograms(source.id, size: size);
    return related.content;
  }

  Future<PageResponse<ProgramModel>> fetchPrograms({
    String? search,
    List<String> keywordNames = const [],
    Filter? chip,
    ProgramSort sort = ProgramSort.latest,
    SortOrder order = SortOrder.desc,
    int page = 0,
    int size = 20,
    bool authorized = false,
  }) async {
    final response = await _client.get(
      ApiEndpoints.programs,
      queryParameters: {
        'search': search,
        'keywordNames': keywordNames.isEmpty ? null : keywordNames,
        'chip': chip?.apiChip,
        'sort': sort.apiValue,
        'order': order.apiValue,
        'page': page,
        'size': size,
      },
      authorized: authorized,
    );
    final pageResponse = ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, ProgramModel.fromJson),
    ).data;
    return enrichMissingPeriodDetails(pageResponse, authorized: authorized);
  }

  Future<PageResponse<ProgramModel>> fetchBannerPrograms() {
    return fetchPrograms(
      sort: ProgramSort.latest,
      order: SortOrder.desc,
      page: 0,
      size: 5,
    );
  }

  Future<PageResponse<ProgramModel>> fetchClosingSoon({
    Filter? chip,
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get(
      ApiEndpoints.programsClosingSoon,
      queryParameters: {'chip': chip?.apiChip, 'page': page, 'size': size},
    );
    final pageResponse = ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, ProgramModel.fromJson),
    ).data;
    return enrichMissingPeriodDetails(pageResponse);
  }

  Future<PageResponse<ProgramModel>> fetchHotPrograms({
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get(
      ApiEndpoints.programsHot,
      queryParameters: {'page': page, 'size': size},
    );
    final pageResponse = ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, ProgramModel.fromJson),
    ).data;
    return enrichMissingPeriodDetails(pageResponse);
  }

  /// Fetches authenticated recommendations without changing the server's order.
  ///
  /// Uses only the list endpoint; detail reads can increment program view counts.
  Future<VibeMateRecommendations> fetchVibeMateRecommendations({
    int page = 0,
    int size = 8,
  }) async {
    final response = await _client.get(
      ApiEndpoints.programsVibeMateRecommend,
      queryParameters: {'page': page, 'size': size},
      authorized: true,
    );
    return ApiResponse.fromJson(
      response,
      (data) => VibeMateRecommendations.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    ).data;
  }

  Future<PageResponse<ProgramModel>> fetchHotKeywordPrograms({
    ProgramType? programType,
    Filter? chip,
    bool? includeEnded,
    int topN = 5,
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get(
      ApiEndpoints.programsHotKeywords,
      queryParameters: {
        'programType': programType?.apiValue,
        'chip': chip?.apiChip,
        'includeEnded': ?includeEnded,
        'topN': topN,
        'page': page,
        'size': size,
      },
    );
    final pageResponse = ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, ProgramModel.fromJson),
    ).data;
    return enrichMissingPeriodDetails(pageResponse);
  }

  /// Returns public cards ranked by how often users selected their taste keywords.
  ///
  /// The server owns ranking and tie-breaking. This endpoint takes no token,
  /// keyword filter, or sort parameter; it does not expose the winning keyword.
  Future<PageResponse<ProgramModel>> fetchMostSelectedTastePrograms({
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get(
      ApiEndpoints.programsMostSelectedTastes,
      queryParameters: {'page': page, 'size': size},
    );
    return ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, ProgramModel.fromJson),
    ).data;
  }

  /// Returns keyword-ranked random cards; selection and deduplication are server-owned.
  Future<List<TasteProgramCard>> fetchRandomTasteProgramCards({
    int size = 15,
  }) async {
    final response = await _client.get(
      ApiEndpoints.programsMostSelectedTastesRandom,
      queryParameters: {'size': size},
      authorized: false,
    );
    return ApiResponse.fromJson(response, (data) {
      if (data is! List) {
        throw const FormatException('Expected a taste program card array.');
      }
      return data
          .map(
            (item) => TasteProgramCard.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    }).data;
  }

  Future<PageResponse<ProgramModel>> fetchMapPrograms({
    required double southWestLatitude,
    required double southWestLongitude,
    required double northEastLatitude,
    required double northEastLongitude,
    String? chip,
  }) async {
    final response = await _client.get(
      ApiEndpoints.programsMap,
      queryParameters: {
        'swLat': southWestLatitude,
        'swLng': southWestLongitude,
        'neLat': northEastLatitude,
        'neLng': northEastLongitude,
        'chip': chip,
      },
    );
    final pageResponse = ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, ProgramModel.fromJson),
    ).data;
    return enrichMissingPeriodDetails(pageResponse);
  }

  Future<PageResponse<ProgramModel>> fetchNearbyPrograms({
    required double latitude,
    required double longitude,
    double radiusKm = 5,
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get(
      ApiEndpoints.programsNearby,
      queryParameters: {
        'lat': latitude,
        'lng': longitude,
        'radiusKm': radiusKm,
        'page': page,
        'size': size,
      },
    );
    final pageResponse = ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, ProgramModel.fromJson),
    ).data;
    return enrichMissingPeriodDetails(pageResponse);
  }

  Future<ProgramModel> fetchProgram(
    String id, {
    bool authorized = false,
  }) async {
    final program = await _fetchProgramRaw(id, authorized: authorized);
    await _enrichPublicCurationFlags([program]);
    return program;
  }

  Future<ProgramModel> _fetchProgramRaw(
    String id, {
    bool authorized = false,
  }) async {
    final response = await _client.get(
      ApiEndpoints.program(id),
      authorized: authorized || AuthState.instance.isLoggedIn,
    );
    return ApiResponse.fromJson(
      response,
      (data) =>
          ProgramModel.fromJson(data as Map<String, dynamic>? ?? const {}),
    ).data;
  }

  Future<PageResponse<ProgramModel>> enrichMissingPeriodDetails(
    PageResponse<ProgramModel> page, {
    bool authorized = false,
  }) async {
    final content = await Future.wait(
      page.content.map((program) async {
        if (program.cardDateText.isNotEmpty || program.id.isEmpty) {
          return program;
        }
        try {
          final detail = await _fetchProgramRaw(
            program.id,
            authorized: authorized,
          );
          detail.ended = detail.ended || program.ended;
          return detail;
        } catch (_) {
          return program;
        }
      }),
    );
    await _enrichPublicCurationFlags(content);
    return PageResponse<ProgramModel>(
      content: content,
      page: page.page,
      size: page.size,
      totalElements: page.totalElements,
      totalPages: page.totalPages,
      first: page.first,
      last: page.last,
      hasPrevious: page.hasPrevious,
      hasNext: page.hasNext,
    );
  }

  Future<ProgramModel> updateProgram({
    required String id,
    required Map<String, dynamic> program,
    List<String> imagePaths = const [],
  }) async {
    final response = await _client.putMultipart(
      ApiEndpoints.program(id),
      jsonPart: program,
      filePaths: imagePaths,
      authorized: true,
    );
    return ApiResponse.fromJson(
      response,
      (data) =>
          ProgramModel.fromJson(data as Map<String, dynamic>? ?? const {}),
    ).data;
  }

  Future<ProgramModel> createProgram({
    required Map<String, dynamic> program,
    List<String> imagePaths = const [],
  }) async {
    final response = await _client.postMultipart(
      ApiEndpoints.programs,
      jsonPart: program,
      filePaths: imagePaths,
      authorized: true,
    );
    return ApiResponse.fromJson(
      response,
      (data) =>
          ProgramModel.fromJson(data as Map<String, dynamic>? ?? const {}),
    ).data;
  }

  Future<void> deleteProgram(String id) async {
    await _client.delete(ApiEndpoints.program(id), authorized: true);
  }

  Future<List<String>> fetchThumbnailUrls() async {
    final response = await _client.get(ApiEndpoints.programThumbnails);
    final data = response['data'];
    if (data is List) {
      return data
          .map((item) {
            if (item is Map) return item['imageUrl'] as String?;
            if (item is String) return item;
            return null;
          })
          .whereType<String>()
          .where((url) => url.isNotEmpty)
          .map(_normalizeImageUrl)
          .toList();
    }
    return const [];
  }

  String _normalizeImageUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    return 'https://$trimmed';
  }
}
