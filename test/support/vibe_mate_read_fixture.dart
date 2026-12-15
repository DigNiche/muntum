import 'dart:async';

import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/services/guest_taste_service.dart';

class VibeMateGuestFixture extends GuestTasteService {
  @override
  Future<List<GuestTasteRecommendation>> load() async => [];
}

/// A GET-only, in-memory API fixture shared by widget and native UI tests.
class VibeMateReadFixture extends ApiClient {
  String label = '추천 프로그램';
  String? emptyReason;
  bool emptyWithoutReason = false;
  int programCount = 4;
  Object? error;
  Completer<void>? pendingVibe;
  Completer<void>? pendingPublic;
  final reads =
      <({String path, Map<String, dynamic>? query, bool authorized})>[];

  int get recommendationReads => reads
      .where((read) => read.path == ApiEndpoints.programsVibeMateRecommend)
      .length;

  Map<String, dynamic> program(int index, String title) => {
    'id': 'vibe-fixture-$index',
    'title': '$title $index',
    'programType': 'EXHIBITION',
    'venueName': index.isOdd ? '그라운드시소 이스트' : '서강도서관',
    'startDate': '2026-12-01',
    'endDate': '2026-12-31',
    'status': 'ACTIVE',
    'thumbnailUrl': null,
    'keywords': <Object>[],
  };

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    reads.add((path: path, query: queryParameters, authorized: authorized));
    final vibe = path == ApiEndpoints.programsVibeMateRecommend;
    // Capture response values at request time, not when a delayed read completes.
    final content = vibe
        ? [
            if (emptyReason == null && !emptyWithoutReason)
              for (var index = 1; index <= programCount; index++)
                program(index, label),
          ]
        : [if (!path.endsWith('/curations')) program(0, '기존 프로그램')];
    final response = <String, dynamic>{
      'message': '조회 성공',
      'data': {
        'content': content,
        'page': 0,
        'size': 8,
        'totalElements': content.length,
        'totalPages': content.isEmpty ? 0 : 1,
        'first': true,
        'last': true,
        'hasPrevious': false,
        'hasNext': false,
        if (vibe) 'emptyReason': emptyReason,
      },
    };
    await (vibe ? pendingVibe?.future : pendingPublic?.future);
    if (vibe && error != null) throw error!;
    return response;
  }
}
