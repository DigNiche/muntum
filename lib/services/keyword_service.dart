import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/models/keyword_model.dart';
import 'package:muntum/models/keyword_type.dart';
import 'package:muntum/models/program_model.dart';

class KeywordService {
  KeywordService({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  /// Loads every management page so local name search includes all keywords.
  Future<List<KeywordModel>> fetchAllManagementKeywords() async {
    final keywords = <String, KeywordModel>{};
    var page = 0;
    while (true) {
      final result = await fetchManagementKeywords(page: page);
      final previousCount = keywords.length;
      for (final keyword in result.content) {
        if (keyword.id.isEmpty) throw const FormatException('키워드 ID가 없어요.');
        keywords[keyword.id] = keyword;
      }
      if (!result.hasMore || result.content.isEmpty) break;
      if (keywords.length == previousCount) {
        throw const FormatException('키워드 목록의 다음 페이지를 확인하지 못했어요.');
      }
      page++;
    }
    return keywords.values.toList();
  }

  Future<PageResponse<ProgramModel>> fetchKeywordPrograms(
    String keywordId, {
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get(
      ApiEndpoints.keywordPrograms(keywordId),
      authorized: true,
      queryParameters: {'page': page, 'size': size},
    );
    final data = response['data'];
    if (data is! Map<String, dynamic> ||
        data['content'] is! List ||
        data['totalElements'] is! int) {
      throw const FormatException('연결된 프로그램을 확인하지 못했어요.');
    }
    return PageResponse.fromJson(data, ProgramModel.fromJson);
  }

  /// Retrieves current metadata before a name-only edit.
  Future<KeywordModel> fetchManagementKeyword(String id) async {
    final response = await _client.get(
      ApiEndpoints.keyword(id),
      authorized: true,
    );
    return _parseKeyword(response);
  }

  /// Registers a keyword using the explicitly selected API type.
  Future<KeywordModel> createManagementKeyword(
    String name, {
    required KeywordType type,
  }) async {
    final response = await _client.post(
      ApiEndpoints.registerKeyword,
      authorized: true,
      body: {'name': _validatedName(name), 'type': type.apiValue},
    );
    return _parseKeyword(response);
  }

  /// Updates the name and type while preserving existing optional metadata.
  Future<KeywordModel> renameManagementKeyword(
    KeywordModel original,
    String name, {
    required KeywordType type,
  }) async {
    final response = await _client.put(
      ApiEndpoints.keyword(original.id),
      authorized: true,
      body: {
        'name': _validatedName(name),
        'type': type.apiValue,
        if (original.description != null) 'description': original.description,
        if (original.category != null) 'categories': original.category,
      },
    );
    return _parseKeyword(response);
  }

  /// Deletes a keyword after the UI has obtained explicit confirmation.
  Future<void> deleteManagementKeyword(String id) async {
    await _client.delete(ApiEndpoints.keyword(id), authorized: true);
  }

  String _validatedName(String value) {
    final name = value.trim();
    if (name.isEmpty || name.runes.length > 50) {
      throw const FormatException('키워드는 1~50자로 입력해주세요.');
    }
    return name;
  }

  KeywordModel _parseKeyword(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('키워드 처리 결과를 확인하지 못했어요. 목록을 새로고침해주세요.');
    }
    final keyword = KeywordModel.fromJson(data);
    if (keyword.id.isEmpty || keyword.name.isEmpty) {
      throw const FormatException('키워드 처리 결과를 확인하지 못했어요. 목록을 새로고침해주세요.');
    }
    return keyword;
  }

  Future<PageResponse<KeywordModel>> fetchManagementKeywords({
    int page = 0,
    int size = 100,
  }) async {
    final response = await _client.get(
      ApiEndpoints.keywords,
      authorized: true,
      queryParameters: {'page': page, 'size': size},
    );
    return ApiResponse.fromJson(
      response,
      (data) => PageResponse.fromJson(data, KeywordModel.fromJson),
    ).data;
  }

  Future<List<KeywordModel>> fetchTaggedKeywords() async {
    final response = await _client.get(ApiEndpoints.taggedKeywords);
    final data = response['data'];
    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => KeywordModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    return PageResponse.fromJson(data, KeywordModel.fromJson).content;
  }

  Future<List<KeywordModel>> fetchTopKeywords({int topN = 6}) async {
    final response = await _client.get(
      ApiEndpoints.topKeywords,
      queryParameters: {'topN': topN},
    );
    final data = response['data'];
    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => KeywordModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    return PageResponse.fromJson(data, KeywordModel.fromJson).content;
  }
}
