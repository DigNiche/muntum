import 'package:flutter_test/flutter_test.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/models/keyword_model.dart';
import 'package:muntum/models/keyword_type.dart';
import 'package:muntum/services/keyword_service.dart';

void main() {
  test(
    'linked programs request manager pages and use the server total',
    () async {
      final client = _Client();
      final result = await KeywordService(
        client: client,
      ).fetchKeywordPrograms('uuid-one', page: 1);
      expect(client.calls.single, {
        'method': 'GET',
        'path': '/api/v1/keywords/uuid-one/programs',
        'authorized': true,
        'query': {'page': 1, 'size': 20},
      });
      expect(result.totalElements, 21);
      expect(result.content.single.title, '숨김 전시');
      expect(result.hasMore, isFalse);
    },
  );

  test(
    'management reads all pages, retains UUIDs, and parses both category spellings',
    () async {
      final client = _Client();
      final items = await KeywordService(
        client: client,
      ).fetchAllManagementKeywords();
      expect(items.map((item) => item.id), ['uuid-one', 'uuid-two']);
      expect(items.map((item) => item.category), ['몰입/감상', '체험/활동']);
      expect(client.calls, [
        {
          'method': 'GET',
          'path': '/api/v1/keywords',
          'authorized': true,
          'query': {'page': 0, 'size': 100},
        },
        {
          'method': 'GET',
          'path': '/api/v1/keywords',
          'authorized': true,
          'query': {'page': 1, 'size': 100},
        },
      ]);
    },
  );

  for (final type in KeywordType.values) {
    test(
      'create sends the trimmed name and selected Korean type ${type.apiValue}',
      () async {
        final client = _Client();
        final keyword = await KeywordService(
          client: client,
        ).createManagementKeyword('  익숙한 것을 새롭게  ', type: type);
        expect(keyword.id, 'uuid-one');
        expect(client.calls.single, {
          'method': 'POST',
          'path': '/api/v1/keywords/taste/keyword',
          'authorized': true,
          'body': {'name': '익숙한 것을 새롭게', 'type': type.apiValue},
        });
      },
    );
  }

  test('type parsing never invents a default for invalid API values', () {
    for (final type in KeywordType.values) {
      expect(KeywordType.fromApiValue(type.apiValue), type);
    }
    for (final value in [null, '', 'THEME', '테마 ', '알 수 없는 유형']) {
      expect(KeywordType.fromApiValue(value), isNull);
    }
  });

  test(
    'detail GET and rename PUT preserve the latest non-name fields',
    () async {
      final client = _Client();
      final service = KeywordService(client: client);
      final detail = await service.fetchManagementKeyword('uuid-one');
      await service.renameManagementKeyword(
        detail,
        '  수정된 키워드  ',
        type: KeywordType.subject,
      );
      expect(client.calls.first['method'], 'GET');
      expect(client.calls.first['path'], '/api/v1/keywords/uuid-one');
      expect(client.calls.last, {
        'method': 'PUT',
        'path': '/api/v1/keywords/uuid-one',
        'authorized': true,
        'body': {
          'name': '수정된 키워드',
          'type': '주제',
          'description': '기존 설명',
          'categories': '몰입/감상',
        },
      });
    },
  );

  test(
    'an existing keyword without a type requires an explicit selection, not invented metadata',
    () async {
      final client = _Client();
      await KeywordService(client: client).renameManagementKeyword(
        const KeywordModel(id: 'uuid-one', name: '기존'),
        '변경',
        type: KeywordType.situation,
      );
      expect(client.calls.single['body'], {'name': '변경', 'type': '상황'});
    },
  );

  test(
    'deletion uses the verified DELETE path without a body or status PATCH',
    () async {
      final client = _Client();
      await KeywordService(client: client).deleteManagementKeyword('uuid-one');
      expect(client.calls.single, {
        'method': 'DELETE',
        'path': '/api/v1/keywords/uuid-one',
        'authorized': true,
      });
    },
  );

  test('blank and too-long names never issue a request', () async {
    final client = _Client();
    final service = KeywordService(client: client);
    for (final value in ['  ', List.filled(51, '가').join()]) {
      await expectLater(
        service.createManagementKeyword(value, type: KeywordType.theme),
        throwsFormatException,
      );
    }
    expect(client.calls, isEmpty);
  });

  for (final code in ['K002', 'K003', 'A005']) {
    test('$code is not reported as a successful mutation', () async {
      final client = _Client()
        ..failure = ApiException(message: code, code: code);
      await expectLater(
        KeywordService(
          client: client,
        ).createManagementKeyword('키워드', type: KeywordType.theme),
        throwsA(isA<ApiException>()),
      );
    });
  }

  test('a malformed success response does not create a fake keyword', () async {
    final client = _Client()..malformed = true;
    await expectLater(
      KeywordService(
        client: client,
      ).createManagementKeyword('키워드', type: KeywordType.theme),
      throwsFormatException,
    );
  });

  test(
    'a server repeating the same non-final page cannot loop forever',
    () async {
      final client = _Client()..repeatPage = true;
      await expectLater(
        KeywordService(client: client).fetchAllManagementKeywords(),
        throwsFormatException,
      );
      expect(client.calls.length, 2);
    },
  );
}

class _Client extends ApiClient {
  final calls = <Map<String, Object?>>[];
  Object? failure;
  bool malformed = false;
  bool repeatPage = false;
  final detail = <String, dynamic>{
    'id': 'uuid-one',
    'name': '가만히 못 있는 편',
    'type': '테마',
    'description': '기존 설명',
    'categories': '몰입/감상',
  };

  Map<String, dynamic> response() {
    if (failure != null) throw failure!;
    return {'data': malformed ? null : detail};
  }

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    calls.add({
      'method': 'GET',
      'path': path,
      'authorized': authorized,
      'query': ?queryParameters,
    });
    if (path == '/api/v1/keywords/uuid-one/programs') {
      return {
        'data': {
          'content': [
            {
              'id': 'p',
              'title': '숨김 전시',
              'status': 'HIDDEN',
              'programType': 'EXHIBITION',
            },
          ],
          'page': 1,
          'size': 20,
          'totalElements': 21,
          'last': true,
        },
      };
    }
    if (path != '/api/v1/keywords') return response();
    final first = queryParameters?['page'] == 0 || repeatPage;
    return {
      'data': {
        'content': first
            ? [detail]
            : [
                {'id': 'uuid-two', 'name': '두 번째', 'category': '체험/활동'},
              ],
        'number': first ? 0 : 1,
        'last': !first,
        'size': 100,
        'totalElements': 2,
        'totalPages': 2,
      },
    };
  }

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    calls.add({
      'method': 'POST',
      'path': path,
      'authorized': authorized,
      'body': body,
    });
    return response();
  }

  @override
  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
    bool authorized = false,
  }) async {
    calls.add({
      'method': 'PUT',
      'path': path,
      'authorized': authorized,
      'body': body,
    });
    return response();
  }

  @override
  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    calls.add({'method': 'DELETE', 'path': path, 'authorized': authorized});
    if (failure != null) throw failure!;
    return {'status': 200, 'data': null};
  }
}
