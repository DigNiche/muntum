import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/stores/program_scrap_store.dart';

class ScrapService {
  ScrapService({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  /// Reads matching bookmark IDs without fetching program details or changing stores.
  Future<Set<String>> fetchScrappedIdsFor(Set<String> programIds) async {
    if (programIds.isEmpty) return {};
    final found = <String>{};
    var page = 0;
    while (true) {
      final response = await _client.get(
        ApiEndpoints.myScraps,
        authorized: true,
        queryParameters: {'page': page, 'size': 100},
      );
      final result = PageResponse<String>.fromJson(
        response['data'],
        (item) => item['id'] as String,
      );
      found.addAll(result.content.where(programIds.contains));
      if (!result.hasMore || found.length == programIds.length) break;
      page++;
    }
    return found;
  }

  Future<void> scrapProgram(String programId) async {
    await _client.post(ApiEndpoints.scrap(programId), authorized: true);
  }

  Future<void> unscrapProgram(String programId) async {
    await _client.delete(ApiEndpoints.scrap(programId), authorized: true);
  }

  Future<PageResponse<ProgramModel>> fetchMyScraps({
    int page = 0,
    int size = 20,
    bool syncStore = true,
  }) async {
    final response = await _client.get(
      ApiEndpoints.myScraps,
      authorized: true,
      queryParameters: {'page': page, 'size': size},
    );
    final pageResponse = ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, ProgramModel.fromJson),
    ).data;
    final enrichedPage = await ProgramService().enrichMissingPeriodDetails(
      pageResponse,
      authorized: true,
    );
    for (final program in enrichedPage.content) {
      program.isBookmark = true;
    }
    if (syncStore) {
      ProgramScrapStore.instance.replaceScrappedPrograms(
        enrichedPage.content,
        notify: false,
      );
    }
    return enrichedPage;
  }
}
