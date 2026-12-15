import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/models/curation_model.dart';
import 'package:muntum/models/curation_like_model.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/utils/single_line_text.dart';

class CurationService {
  CurationService({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  Future<PageResponse<CuratorFeedPostData>> fetchPublicFeed({
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get(
      ApiEndpoints.curations,
      authorized: AuthState.instance.isLoggedIn,
      queryParameters: {'page': page, 'size': size},
    );
    return PageResponse.fromJson(
      response['data'],
      CuratorFeedPostData.fromJson,
    );
  }

  Future<PageResponse<PublicCurationModel>> fetchProgramCurations(
    String programId, {
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get(
      ApiEndpoints.programCurations(programId),
      authorized: AuthState.instance.isLoggedIn,
      queryParameters: {'page': page, 'size': size},
    );
    return ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, PublicCurationModel.fromJson),
    ).data;
  }

  Future<PublicCurationModel> fetchProgramCurationDetail(
    String programId,
    String curationId,
  ) async {
    final response = await _client.get(
      ApiEndpoints.programCuration(programId, curationId),
      authorized: AuthState.instance.isLoggedIn,
    );
    return ApiResponse.fromJson(
      response,
      (data) => PublicCurationModel.fromJson(
        data as Map<String, dynamic>? ?? const {},
      ),
    ).data;
  }

  Future<CuratorProfileModel> fetchMyProfile() async {
    final response = await _client.get(
      ApiEndpoints.myCuratorProfile,
      authorized: true,
    );
    return ApiResponse.fromJson(
      response,
      (data) => CuratorProfileModel.fromJson(
        data as Map<String, dynamic>? ?? const {},
      ),
    ).data;
  }

  Future<PageResponse<CurationModel>> fetchMine({
    CurationStatus? status,
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get(
      ApiEndpoints.myCurations,
      authorized: true,
      queryParameters: {
        'status': status == null ? null : _statusValue(status),
        'page': page,
        'size': size,
      },
    );
    return ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, CurationModel.fromJson),
    ).data;
  }

  Future<List<CurationModel>> fetchAllMineWithDetails() async {
    final summaries = <CurationModel>[];
    var pageNumber = 0;
    while (true) {
      final page = await fetchMine(page: pageNumber, size: 100);
      summaries.addAll(page.content);
      if (!page.hasMore || page.content.isEmpty) break;
      pageNumber = page.page + 1;
    }
    final details = await Future.wait<CurationModel?>(
      summaries.map((summary) async {
        try {
          return summary.mergeDetails(await fetchMyDetail(summary.id));
        } on ApiException catch (error) {
          // A deletion can happen between list and detail requests.
          // Do not restore a record the server says no longer exists.
          if (error.statusCode == 404 && error.code == 'CU001') return null;
          return summary;
        } catch (_) {
          return summary;
        }
      }),
    );
    return details.whereType<CurationModel>().toList();
  }

  Future<CurationModel> fetchMyDetail(String id) async {
    final response = await _client.get(
      ApiEndpoints.myCuration(id),
      authorized: true,
    );
    return _parseCuration(response);
  }

  Future<CurationModel> submit({
    required String programTitle,
    required String place,
    required String tagline,
    required String content,
    List<String> imagePaths = const [],
  }) async {
    final response = await _client.postMultipart(
      ApiEndpoints.curations,
      authorized: true,
      jsonFieldName: 'curation',
      fileFieldName: 'images',
      jsonPart: {
        'submittedProgramTitle': programTitle,
        'submittedPlace': place,
        'tagline': singleLineIntroduction(tagline),
        'content': content,
      },
      filePaths: imagePaths,
    );
    return _parseCuration(response);
  }

  Future<CurationModel> update({
    required String id,
    required String programTitle,
    required String place,
    required String tagline,
    required String content,
    List<String> imagePaths = const [],
  }) async {
    final response = await _client.putMultipart(
      ApiEndpoints.curation(id),
      authorized: true,
      jsonFieldName: 'curation',
      fileFieldName: 'images',
      jsonPart: {
        'submittedProgramTitle': programTitle,
        'submittedPlace': place,
        'tagline': singleLineIntroduction(tagline),
        'content': content,
      },
      filePaths: imagePaths,
    );
    return _parseCuration(response);
  }

  Future<CurationModel> resubmit(String id) async {
    final response = await _client.patch(
      ApiEndpoints.resubmitCuration(id),
      authorized: true,
    );
    return _parseCuration(response);
  }

  Future<void> delete(String id) async {
    await _client.delete(ApiEndpoints.curation(id), authorized: true);
  }

  /// Sets a desired state instead of toggling, so retries remain idempotent.
  Future<CurationLikeModel> setLiked(String id, {required bool liked}) async {
    final path = ApiEndpoints.curationLike(id);
    final response = liked
        ? await _client.put(path, authorized: true)
        : await _client.delete(path, authorized: true);
    return ApiResponse.fromJson(
      response,
      (data) => CurationLikeModel.fromJson(data as Map<String, dynamic>),
    ).data;
  }

  CurationModel _parseCuration(Map<String, dynamic> response) {
    return ApiResponse.fromJson(
      response,
      (data) =>
          CurationModel.fromJson(data as Map<String, dynamic>? ?? const {}),
    ).data;
  }

  String _statusValue(CurationStatus status) => switch (status) {
    CurationStatus.pending => 'PENDING',
    CurationStatus.approved => 'APPROVED',
    CurationStatus.changesRequested => 'CHANGES_REQUESTED',
    CurationStatus.unknown => '',
  };
}
