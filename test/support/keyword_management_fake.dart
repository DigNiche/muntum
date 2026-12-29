import 'dart:async';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/models/keyword_model.dart';
import 'package:muntum/models/keyword_type.dart';
import 'package:muntum/services/keyword_service.dart';

/// An in-memory data source; widget tests never mutate the production server.
class FakeKeywordManagementService extends KeywordService {
  FakeKeywordManagementService({int count = 3})
    : keywords = List.generate(
        count,
        (index) => KeywordModel(
          id: 'keyword-$index',
          name: index == 0 ? '가만히 못 있는 편' : '키워드 $index',
          type: '테마',
          category: '체험/활동',
          description: '기존 설명',
        ),
      );

  @override
  Future<PageResponse<ProgramModel>> fetchKeywordPrograms(
    String keywordId, {
    int page = 0,
    int size = 20,
  }) async => PageResponse.fromList([]);

  final List<KeywordModel> keywords;
  int listCalls = 0;
  int detailCalls = 0;
  int createCalls = 0;
  int renameCalls = 0;
  int deleteCalls = 0;
  String? lastName;
  KeywordType? lastType;
  KeywordModel? original;
  Object? listError;
  Object? detailError;
  Object? mutationError;
  Completer<List<KeywordModel>>? pendingList;
  Completer<KeywordModel>? pendingDetail;
  Completer<KeywordModel>? pendingSave;

  @override
  Future<List<KeywordModel>> fetchAllManagementKeywords() async {
    listCalls++;
    if (listError != null) throw listError!;
    return pendingList?.future ?? List.of(keywords);
  }

  @override
  Future<KeywordModel> fetchManagementKeyword(String id) async {
    detailCalls++;
    if (detailError != null) throw detailError!;
    return pendingDetail?.future ??
        keywords.firstWhere((item) => item.id == id);
  }

  @override
  Future<KeywordModel> createManagementKeyword(
    String name, {
    required KeywordType type,
  }) async {
    createCalls++;
    lastName = name;
    lastType = type;
    if (mutationError != null) throw mutationError!;
    final keyword = pendingSave != null
        ? await pendingSave!.future
        : KeywordModel(id: 'new-$createCalls', name: name, type: type.apiValue);
    keywords.add(keyword);
    return keyword;
  }

  @override
  Future<KeywordModel> renameManagementKeyword(
    KeywordModel original,
    String name, {
    required KeywordType type,
  }) async {
    renameCalls++;
    this.original = original;
    lastName = name;
    lastType = type;
    if (mutationError != null) throw mutationError!;
    final keyword = KeywordModel(
      id: original.id,
      name: name,
      type: type.apiValue,
      category: original.category,
      description: original.description,
    );
    keywords[keywords.indexWhere((item) => item.id == original.id)] = keyword;
    return keyword;
  }

  @override
  Future<void> deleteManagementKeyword(String id) async {
    deleteCalls++;
    if (mutationError != null) throw mutationError!;
    keywords.removeWhere((item) => item.id == id);
  }
}
