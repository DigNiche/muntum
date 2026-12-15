import 'package:flutter_test/flutter_test.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/models/vibe_mate_recommendations.dart';
import 'package:muntum/services/program_service.dart';

import 'support/vibe_mate_read_fixture.dart';

void main() {
  test(
    'requests only the authenticated recommendation endpoint and page/size',
    () async {
      final api = VibeMateReadFixture();
      final result = await ProgramService(
        client: api,
      ).fetchVibeMateRecommendations();
      expect(api.reads, hasLength(1));
      expect(api.reads.single.path, '/api/v1/programs/me/vibe-mate-recommend');
      expect(api.reads.single.authorized, isTrue);
      expect(api.reads.single.query, {'page': 0, 'size': 8});
      expect(result.programs.content.map((program) => program.id), [
        'vibe-fixture-1',
        'vibe-fixture-2',
        'vibe-fixture-3',
        'vibe-fixture-4',
      ]);
      expect(result.programs.content.first.locationName, '그라운드시소 이스트');
      expect(result.programs.content.first.startDate, '2026-12-01');
      expect(result.emptyReason, isNull);
    },
  );

  for (final reason in [
    'NOT_ENOUGH_TASTE_KEYWORDS',
    'NOT_ENOUGH_VIBEMATE',
    'NO_CANDIDATES',
    'FUTURE_REASON',
    null,
  ]) {
    test('preserves emptyReason $reason independently of an empty page', () {
      final result = VibeMateRecommendations.fromJson({
        'content': <Object>[],
        'emptyReason': reason,
        'page': 3,
        'size': 8,
        'totalElements': 16,
        'totalPages': 2,
        'last': true,
      });
      expect(result.emptyReason, reason);
      expect(result.programs.content, isEmpty);
      expect(result.programs.page, 3);
      expect(result.programs.totalElements, 16);
    });
  }

  test(
    'supports pagination without passing client sort or adding detail reads',
    () async {
      final api = VibeMateReadFixture();
      await ProgramService(
        client: api,
      ).fetchVibeMateRecommendations(page: 2, size: 16);
      expect(api.reads.single.query, {'page': 2, 'size': 16});
      expect(api.reads.single.path, ApiEndpoints.programsVibeMateRecommend);
    },
  );

  test(
    'propagates authentication and server failures without public fallback',
    () async {
      for (final status in [401, 500]) {
        final api = VibeMateReadFixture()
          ..error = ApiException(statusCode: status, message: '서버 오류 원문');
        await expectLater(
          ProgramService(client: api).fetchVibeMateRecommendations(),
          throwsA(
            isA<ApiException>().having(
              (error) => error.statusCode,
              'status',
              status,
            ),
          ),
        );
        expect(api.reads, hasLength(1));
      }
    },
  );
}
