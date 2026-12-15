import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/models/taste_program_card.dart';
import 'package:muntum/services/guest_taste_service.dart';
import 'package:muntum/services/program_service.dart';

Map<String, dynamic> _card(
  String id, {
  String keyword = '서버가 선정한 키워드',
  bool ended = false,
  String status = 'ACTIVE',
  String? thumbnail = 'images.test/poster.jpg',
}) => {
  'program': {
    'id': id,
    'title': '프로그램 $id',
    'status': status,
    'ended': ended,
    'thumbnailUrl': thumbnail,
    'keywords': [
      {'id': 'unrelated', 'name': '칩으로 쓰면 안 되는 첫 키워드'},
    ],
  },
  'featuredKeyword': {'id': 'featured-$id', 'name': keyword},
};

class _Client extends ApiClient {
  final calls = <Map<String, Object?>>[];
  ApiException? failure;
  Object? data = [_card('program')];

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    calls.add({
      'path': path,
      'query': queryParameters,
      'authorized': authorized,
    });
    if (failure != null) throw failure!;
    return {'message': '취향 키워드 카드 조회에 성공했습니다.', 'data': data};
  }
}

void main() {
  test(
    'parses nested program and featured keyword without program keywords',
    () {
      final json = _card('example');
      (json['program'] as Map).remove('keywords');
      final result = TasteProgramCard.fromJson(json);
      expect(result.program.id, 'example');
      expect(result.program.keywordModels, isEmpty);
      expect(result.featuredKeyword.id, 'featured-example');
      expect(result.featuredKeyword.name, '서버가 선정한 키워드');
      expect(result.program.imageUrls, ['https://images.test/poster.jpg']);
    },
  );

  test('allows the documented nullable thumbnail', () {
    final card = TasteProgramCard.fromJson(_card('no-poster', thumbnail: null));
    expect(card.program.imageUrls, isEmpty);
    expect(card.featuredKeyword.name, '서버가 선정한 키워드');
  });

  test(
    'uses the public random endpoint with size only and no authorization',
    () async {
      final client = _Client();
      final cards = await ProgramService(
        client: client,
      ).fetchRandomTasteProgramCards(size: 5);
      expect(client.calls, [
        {
          'path': '/api/v1/programs/most-selected-tastes-random',
          'query': {'size': 5},
          'authorized': false,
        },
      ]);
      expect(
        ApiEndpoints.programsMostSelectedTastesRandom,
        '/api/v1/programs/most-selected-tastes-random',
      );
      expect(cards.single.program.id, 'program');
    },
  );

  test(
    'guest uses featuredKeyword rather than the first attached keyword',
    () async {
      final client = _Client();
      final cards = await GuestTasteService(
        programs: ProgramService(client: client),
      ).load();
      expect(cards.single.keyword, '서버가 선정한 키워드');
      expect(client.calls.single, {
        'path': ApiEndpoints.programsMostSelectedTastesRandom,
        'query': {'size': 15},
        'authorized': false,
      });
    },
  );

  test(
    'preserves all fifteen cards in server order, without client sampling',
    () async {
      final client = _Client()
        ..data = [for (var i = 0; i < 15; i++) _card('$i', keyword: '키워드 $i')];
      final cards = await GuestTasteService(
        programs: ProgramService(client: client),
      ).load();
      expect(cards.map((card) => card.program.id), [
        for (var i = 0; i < 15; i++) '$i',
      ]);
      expect(cards.map((card) => card.keyword), [
        for (var i = 0; i < 15; i++) '키워드 $i',
      ]);
      expect(client.calls, hasLength(1));
    },
  );

  test(
    'each load requests a new server selection without forcing local variation',
    () async {
      final client = _Client()..data = [_card('first')];
      final guest = GuestTasteService(programs: ProgramService(client: client));
      expect((await guest.load()).single.program.id, 'first');
      client.data = [_card('next')];
      expect((await guest.load()).single.program.id, 'next');
      expect((await guest.load()).single.program.id, 'next');
      expect(client.calls, hasLength(3));
    },
  );

  test(
    'empty and undersized arrays do not paginate, fail or fabricate cards',
    () async {
      for (final count in [0, 1, 3]) {
        final client = _Client()
          ..data = [for (var i = 0; i < count; i++) _card('$i')];
        final cards = await GuestTasteService(
          programs: ProgramService(client: client),
        ).load();
        expect(cards, hasLength(count));
        expect(client.calls, hasLength(1));
      }
    },
  );

  test(
    'missing posters retain their server-paired keyword for the gray placeholder',
    () async {
      final client = _Client()..data = [_card('no-poster', thumbnail: null)];
      final cards = await GuestTasteService(
        programs: ProgramService(client: client),
      ).load();
      expect(cards.single.program.imageUrls, isEmpty);
      expect(cards.single.keyword, '서버가 선정한 키워드');
    },
  );

  test(
    'defensively removes invalid and duplicate cards without mixing keyword pairs',
    () async {
      final client = _Client()
        ..data = [
          _card('first', keyword: ' 첫 번째 '),
          _card('ended', ended: true),
          _card('inactive', status: 'INACTIVE'),
          _card('missing-keyword', keyword: ' '),
          _card(''),
          _card('first', keyword: '중복'),
          _card('last', keyword: '마지막'),
        ];
      final cards = await GuestTasteService(
        programs: ProgramService(client: client),
      ).load();
      expect(cards.map((card) => card.program.id), ['first', 'last']);
      expect(cards.map((card) => card.keyword), ['첫 번째', '마지막']);
    },
  );

  test(
    'rejects the obsolete page shape rather than silently showing an empty list',
    () async {
      final client = _Client()..data = {'content': []};
      await expectLater(
        ProgramService(client: client).fetchRandomTasteProgramCards(),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test(
    'errors propagate without falling back to the old endpoint or authorized calls',
    () async {
      for (final status in [401, 500, 503]) {
        final client = _Client()
          ..failure = ApiException(message: '서버 오류', statusCode: status);
        await expectLater(
          GuestTasteService(programs: ProgramService(client: client)).load(),
          throwsA(isA<ApiException>()),
        );
        expect(client.calls, hasLength(1));
        expect(
          client.calls.single['path'],
          ApiEndpoints.programsMostSelectedTastesRandom,
        );
        expect(client.calls.single['authorized'], false);
      }
    },
  );

  if (Platform.environment['MUNTUM_GUEST_LIVE'] == '1') {
    test(
      'production random endpoint returns parseable server-paired cards',
      () async {
        final cards = await ProgramService().fetchRandomTasteProgramCards();
        expect(cards.length, lessThanOrEqualTo(15));
        expect(
          cards.map((card) => card.program.id).toSet(),
          hasLength(cards.length),
        );
        for (final card in cards) {
          expect(card.program.id, isNotEmpty);
          expect(card.program.status, 'ACTIVE');
          expect(card.featuredKeyword.id, isNotEmpty);
          expect(card.featuredKeyword.name.trim(), isNotEmpty);
        }
        // A successful empty array is valid, so no minimum count is asserted.
      },
    );
  }
}
