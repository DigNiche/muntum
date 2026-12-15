import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/controllers/curation_feed_controller.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/services/curation_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'support/curation_feed_fixture.dart';

void main() {
  tearDown(AuthState.instance.clear);
  test(
    'public feed maps nested program, preview, authors, likes and ordered CDN images',
    () {
      final json = CurationFeedFixtureApi().note(1);
      json['curator'] = {
        'curatorId': null,
        'role': 'CURATOR',
        'nickname': '익명의 큐레이터',
        'profileImageUrl': 'cdn.example.com/avatar.png',
      };
      json['images'] = [
        {'id': '2', 'displayOrder': 2, 'imageUrl': '//cdn.example.com/two.jpg'},
        {
          'id': '1',
          'displayOrder': 1,
          'imageUrl': 'https://cdn.example.com/one.jpg?Signature=keep',
        },
      ];
      json['like'] = {'count': 17, 'liked': true};
      (json['program'] as Map)['thumbnailUrl'] = 'cdn.example.com/program.webp';
      final note = CuratorFeedPostData.fromJson(json);
      expect(note.author, '익명의 큐레이터');
      expect(note.curatorId, isNull);
      expect(note.profileImageUrl, 'https://cdn.example.com/avatar.png');
      expect(note.body, json['contentPreview']);
      expect(note.dateText, '작성일 26.12.14');
      expect(note.program.source!.id, 'program-1');
      expect(
        note.program.source!.imageUrls.single,
        'https://cdn.example.com/program.webp',
      );
      expect(note.imageUrls, [
        'https://cdn.example.com/one.jpg?Signature=keep',
        'https://cdn.example.com/two.jpg',
      ]);
      expect(note.likeCount, 17);
      expect(note.isLiked, isTrue);
      expect(note.source.programId, 'program-1');
      expect(note.source.images.map((image) => image.id), ['1', '2']);
      expect(
        note.source.createdAt,
        DateTime.parse(json['createdAt'] as String),
      );
    },
  );
  for (final loggedIn in [false, true]) {
    test(
      'feed GET uses optional auth=$loggedIn and documented page/size only',
      () async {
        AuthState.instance.replace(
          accessToken: loggedIn ? 'fixture' : null,
          userId: 'viewer',
        );
        final api = CurationFeedFixtureApi();
        final page = await CurationService(
          client: api,
        ).fetchPublicFeed(page: 3, size: 50);
        expect(api.calls.single, (authorized: loggedIn, page: 3, size: 50));
        expect(page.content, isEmpty);
        expect(page.totalElements, 3);
      },
    );
  }
  test(
    'refresh re-reads all loaded pages and publishes only after staging',
    () async {
      final api = CurationFeedFixtureApi(count: 5)..pageCap = 2;
      final controller = CurationFeedController(
        service: CurationService(client: api),
      );
      addTearDown(controller.dispose);
      await controller.load();
      await controller.load(more: true);
      expect(controller.items, hasLength(4));
      api.items.first['tagline'] = '수정된 제목';
      api.pending = Completer<void>();
      final refresh = controller.load(refresh: true);
      expect(controller.items.first.title, '공개 노트 1');
      expect(controller.items, hasLength(4));
      api.pending!.complete();
      await refresh;
      expect(controller.items.first.title, '수정된 제목');
      expect(controller.items, hasLength(4));
      expect(api.calls.map((call) => call.page), [0, 1, 0, 1]);
      await controller.load(more: true);
      expect(controller.items, hasLength(5));
      expect(controller.hasMore, isFalse);
    },
  );
  test(
    'failed refresh keeps rows and retry restarts at page zero, not next page',
    () async {
      final api = CurationFeedFixtureApi(count: 5)..pageCap = 2;
      final controller = CurationFeedController(
        service: CurationService(client: api),
      );
      addTearDown(controller.dispose);
      await controller.load();
      await controller.load(more: true);
      api.failure = const ApiException(message: '서버 오류');
      await expectLater(
        controller.load(refresh: true),
        throwsA(isA<ApiException>()),
      );
      expect(controller.items, hasLength(4));
      await expectLater(controller.retry(), completes);
      expect(controller.error, '서버 오류');
      expect(controller.items, hasLength(4));
      api.failure = null;
      await controller.retry();
      expect(api.calls.map((call) => call.page), [0, 1, 0, 0, 0, 1]);
      expect(controller.items, hasLength(4));
    },
  );
  test('reset and disposal reject late responses', () async {
    final api = CurationFeedFixtureApi()..pending = Completer<void>();
    final controller = CurationFeedController(
      service: CurationService(client: api),
    );
    final initial = controller.load();
    controller.reset();
    api.pending!.complete();
    await initial;
    expect(controller.items, isEmpty);
    expect(controller.hasLoaded, isFalse);
    api.pending = Completer<void>();
    final second = controller.load();
    controller.dispose();
    api.pending!.complete();
    await second;
    expect(controller.items, isEmpty);
  });
}
