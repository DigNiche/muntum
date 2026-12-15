import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/stores/editor_pick_store.dart';

/// Reads public/editor data and submits the documented multipart editorPick/image parts.
class EditorPickService {
  EditorPickService({ApiClient? client}) : _client = client ?? ApiClient();
  final ApiClient _client;

  /// Searches selectable program cards without detail reads that can change view counts.
  Future<PageResponse<ProgramModel>> fetchProgramOptions({
    String? search,
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get(
      ApiEndpoints.programs,
      authorized: true,
      queryParameters: {
        'search': search,
        'sort': 'LATEST',
        'order': 'DESC',
        'page': page,
        'size': size,
      },
    );
    return PageResponse.fromJson(response['data'], ProgramModel.fromJson);
  }

  Future<PageResponse<EditorPickData>> fetchList({
    bool manager = false,
    String? search,
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get(
      manager ? ApiEndpoints.managerEditorPicks : ApiEndpoints.editorPicks,
      authorized: manager,
      queryParameters: {
        'page': page,
        'size': size,
        if (manager && search?.trim().isNotEmpty == true)
          'search': search!.trim(),
      },
    );
    return PageResponse.fromJson(response['data'], EditorPickData.fromJson);
  }

  Future<EditorPickData> fetchDetail(String id, {bool manager = false}) async {
    final response = await _client.get(
      manager
          ? ApiEndpoints.managerEditorPick(id)
          : ApiEndpoints.editorPick(id),
      authorized: manager,
    );
    return EditorPickData.fromJson(
      Map<String, dynamic>.from(response['data'] as Map),
    );
  }

  Future<EditorPickData> save({
    String? id,
    required String title,
    required String description,
    required List<String> programIds,
    String? imagePath,
  }) async {
    final json = <String, dynamic>{
      'title': title.trim(),
      'description': description.trim(),
      'programIds': programIds,
    };
    final response = id == null
        ? await _client.postMultipart(
            ApiEndpoints.managerEditorPicks,
            jsonPart: json,
            jsonFieldName: 'editorPick',
            fileFieldName: 'image',
            filePaths: [?imagePath],
            authorized: true,
          )
        : await _client.putMultipart(
            ApiEndpoints.managerEditorPick(id),
            jsonPart: json,
            jsonFieldName: 'editorPick',
            fileFieldName: 'image',
            filePaths: [?imagePath],
            authorized: true,
          );
    final pick = EditorPickData.fromJson(
      Map<String, dynamic>.from(response['data'] as Map),
    );
    EditorPickStore.instance.changed();
    return pick;
  }

  Future<void> delete(String id) async {
    await _client.delete(ApiEndpoints.managerEditorPick(id), authorized: true);
    EditorPickStore.instance.changed();
  }
}
