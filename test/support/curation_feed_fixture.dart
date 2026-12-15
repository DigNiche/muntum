import 'dart:async';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_endpoints.dart';

/// Public-feed fixtures; application screens never use these records.
class CurationFeedFixtureApi extends ApiClient {
  CurationFeedFixtureApi({int count = 3}) {
    items.addAll(List.generate(count, (index) => note(index + 1)));
  }
  final items = <Map<String, dynamic>>[];
  final calls = <({bool authorized, int page, int size})>[];
  Completer<void>? pending;
  Object? failure;
  int? pageCap;

  Map<String, dynamic> note(int index) => {
    'id': 'note-$index',
    'curator': {
      'curatorId': 'curator-$index',
      'role': 'CURATOR',
      'nickname': '큐레이터 $index',
      'profileImageUrl': null,
    },
    'tagline': '공개 노트 $index',
    'contentPreview': '서버에서 전달한 큐레이션 본문 $index',
    'images': <Object>[],
    'program': {
      'id': 'program-$index',
      'title': '연결 프로그램 $index',
      'venueName': '전시 공간 $index',
      'thumbnailUrl': null,
    },
    'like': {'count': index, 'liked': false},
    'createdAt': '2026-12-14T12:00:00',
  };

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    if (path != ApiEndpoints.curations) {
      throw StateError('Unexpected GET: $path');
    }
    final page = queryParameters?['page'] as int? ?? 0;
    final size = queryParameters?['size'] as int? ?? 20;
    calls.add((authorized: authorized, page: page, size: size));
    final snapshot = items
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    final error = failure;
    await pending?.future;
    if (error != null) throw error;
    final limit = pageCap ?? size;
    final start = (page * limit).clamp(0, snapshot.length);
    final end = (start + limit).clamp(0, snapshot.length);
    return {
      'message': '공개 큐레이션 피드 조회에 성공했습니다.',
      'data': {
        'content': snapshot.sublist(start, end),
        'page': page,
        'size': limit,
        'totalElements': snapshot.length,
        'totalPages': (snapshot.length / limit).ceil(),
        'first': page == 0,
        'last': end >= snapshot.length,
        'hasPrevious': page > 0,
        'hasNext': end < snapshot.length,
      },
    };
  }
}
