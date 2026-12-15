import 'dart:async';
import 'package:image_picker/image_picker.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_endpoints.dart';

/// Memory-only endpoints for UI QA; no production mutations are possible.
class EditorPickFixtureApi extends ApiClient {
  EditorPickFixtureApi({int count = 7}) {
    for (var index = 1; index <= count; index++) {
      items.add(detail(index));
    }
  }
  final items = <Map<String, dynamic>>[];
  final calls =
      <
        ({
          String method,
          String path,
          bool authorized,
          Map<String, dynamic>? query,
        })
      >[];
  final writes =
      <
        ({
          String method,
          String path,
          String jsonField,
          String fileField,
          List<String> paths,
          Map<String, dynamic> body,
        })
      >[];
  final deletedIds = <String>[];
  Set<String> scraps = {};
  Object? failure;
  Object? saveFailure;
  Completer<void>? pending;
  Completer<void>? pendingDetail;
  Completer<void>? pendingSave;
  int? pageCap;
  String? imageUrl;
  Map<String, dynamic> program(int index, {String status = 'ACTIVE'}) => {
    'id': '00000000-0000-4000-8000-${index.toString().padLeft(12, '0')}',
    'title': '프로그램 $index',
    'programType': 'EXHIBITION',
    'venueName': '전시 공간 $index',
    'status': status,
    'thumbnailUrl': imageUrl,
    'startDate': '2026-12-01',
    'endDate': '2026-12-31',
    'keywords': <Object>[],
  };
  Map<String, dynamic> detail(int index) => {
    'id': '10000000-0000-4000-8000-${index.toString().padLeft(12, '0')}',
    'title': index == 1 ? '복잡한건 다음에 볼게요\n편하게 보기 좋은 전시' : '에디터픽 $index',
    'description': '요즘 머릿속이 복잡하지 않으신가요?\n편하게 둘러볼 수 있는 프로그램을 소개합니다.',
    'imageUrl': imageUrl,
    'createdAt': '2026-12-08T17:24:23.854617',
    'updatedAt': '2026-12-08T17:35:12.494670',
    'programs': [
      for (var item = 1; item <= (index == 1 ? 3 : 2); item++) program(item),
    ],
  };
  Map<String, dynamic> page(
    List<Map<String, dynamic>> values,
    int number,
    int size,
  ) {
    final start = (number * size).clamp(0, values.length);
    final end = (start + size).clamp(0, values.length);
    return {
      'content': values.sublist(start, end),
      'page': number,
      'size': size,
      'totalElements': values.length,
      'totalPages': values.isEmpty ? 0 : (values.length / size).ceil(),
      'first': number == 0,
      'last': end >= values.length,
      'hasNext': end < values.length,
      'hasPrevious': number > 0,
    };
  }

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    calls.add((
      method: 'GET',
      path: path,
      authorized: authorized,
      query: queryParameters,
    ));
    final isList =
        path == ApiEndpoints.editorPicks ||
        path == ApiEndpoints.managerEditorPicks;
    final values = items
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    await (isList ? pending?.future : pendingDetail?.future);
    if (failure != null) throw failure!;
    if (isList) {
      final search = queryParameters?['search'] as String? ?? '';
      final manager = path == ApiEndpoints.managerEditorPicks;
      final data = values
          .where((item) => (item['title'] as String).contains(search))
          .map(
            (item) => <String, dynamic>{
              'id': item['id'],
              'title': item['title'],
              'imageUrl': imageUrl ?? item['imageUrl'],
              'createdAt': item['createdAt'],
              if (manager) 'updatedAt': item['updatedAt'],
              if (manager) 'programCount': (item['programs'] as List).length,
            },
          )
          .toList();
      return {
        'message': '목록 조회 성공',
        'data': page(
          data,
          queryParameters?['page'] as int? ?? 0,
          pageCap ?? queryParameters?['size'] as int? ?? 20,
        ),
      };
    }
    if (path == ApiEndpoints.programs) {
      final search = queryParameters?['search'] as String? ?? '';
      return {
        'data': page(
          [for (var index = 1; index <= 8; index++) program(index)]
              .where((item) => (item['title'] as String).contains(search))
              .toList(),
          queryParameters?['page'] as int? ?? 0,
          20,
        ),
      };
    }
    if (path == ApiEndpoints.myScraps) {
      return {
        'data': page(
          [
            for (var index = 1; index <= 8; index++)
              if (scraps.contains(program(index)['id'])) program(index),
          ],
          queryParameters?['page'] as int? ?? 0,
          100,
        ),
      };
    }
    final item = values.firstWhere(
      (item) => item['id'] == path.split('/').last,
    );
    return {
      'data': {...item, 'imageUrl': imageUrl ?? item['imageUrl']},
    };
  }

  Future<Map<String, dynamic>> _save(
    String method,
    String path,
    Map<String, dynamic> json,
    String jsonField,
    String fileField,
    List<String> paths,
    bool authorized,
  ) async {
    calls.add((
      method: method,
      path: path,
      authorized: authorized,
      query: null,
    ));
    writes.add((
      method: method,
      path: path,
      jsonField: jsonField,
      fileField: fileField,
      paths: paths,
      body: json,
    ));
    await pendingSave?.future;
    if (saveFailure != null) throw saveFailure!;
    final item = method == 'POST'
        ? detail(items.length + 1)
        : Map<String, dynamic>.from(
            items.firstWhere((item) => item['id'] == path.split('/').last),
          );
    item.addAll({
      'title': json['title'],
      'description': json['description'],
      'programs': [
        for (final id in json['programIds'] as List)
          program(int.parse((id as String).split('-').last)),
      ],
      'imageUrl': imageUrl ?? item['imageUrl'],
    });
    if (method == 'POST') {
      items.insert(0, item);
    } else {
      items[items.indexWhere((entry) => entry['id'] == item['id'])] = item;
    }
    return {'data': item, 'message': '저장되었습니다.'};
  }

  @override
  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required Map<String, dynamic> jsonPart,
    String jsonFieldName = 'program',
    List<String> filePaths = const [],
    String fileFieldName = 'images',
    bool authorized = false,
  }) => _save(
    'POST',
    path,
    jsonPart,
    jsonFieldName,
    fileFieldName,
    filePaths,
    authorized,
  );
  @override
  Future<Map<String, dynamic>> putMultipart(
    String path, {
    required Map<String, dynamic> jsonPart,
    String jsonFieldName = 'program',
    List<String> filePaths = const [],
    String fileFieldName = 'images',
    bool authorized = false,
  }) => _save(
    'PUT',
    path,
    jsonPart,
    jsonFieldName,
    fileFieldName,
    filePaths,
    authorized,
  );
  @override
  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    calls.add((
      method: 'DELETE',
      path: path,
      authorized: authorized,
      query: queryParameters,
    ));
    if (saveFailure != null) throw saveFailure!;
    deletedIds.add(path.split('/').last);
    items.removeWhere((item) => item['id'] == path.split('/').last);
    return {'message': '에디터픽이 삭제되었습니다.'};
  }
}

class EditorPickFixturePicker extends ImagePicker {
  EditorPickFixturePicker(this.path);
  final String path;
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => XFile(path);
}
