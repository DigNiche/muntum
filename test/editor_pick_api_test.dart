import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/controllers/editor_pick_list_controller.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/services/scrap_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'support/editor_pick_fixture.dart';

void main() {
  setUp(
    () => AuthState.instance.replace(
      accessToken: 'fixture',
      userId: 'viewer',
      role: 'MANAGER',
    ),
  );
  tearDown(AuthState.instance.clear);
  test('normalizes schemeless CDN covers in list and detail responses', () {
    final pick = EditorPickData.fromJson({
      'id': 'cover-test',
      'title': '실제 응답 형식',
      'imageUrl': 'd1kumw248404ec.cloudfront.net/editor-pick/cover.png',
    });
    expect(
      pick.imageUrl,
      'https://d1kumw248404ec.cloudfront.net/editor-pick/cover.png',
    );
  });
  test(
    'public summary leaves unavailable count unknown; detail preserves server program order',
    () {
      final api = EditorPickFixtureApi();
      final summary = EditorPickData.fromJson({
        'id': 'pick',
        'title': '제목',
        'imageUrl': 'https://example.invalid/a.jpg',
      });
      expect(summary.programCount, isNull);
      expect(summary.hasDetails, isFalse);
      final detail = api.detail(1);
      detail['programs'] = [api.program(3, status: 'ENDED'), api.program(1)];
      final parsed = EditorPickData.fromJson(detail);
      expect(parsed.programCount, 2);
      expect(parsed.hasDetails, isTrue);
      expect(parsed.programs.map((item) => item.source!.id), [
        api.program(3)['id'],
        api.program(1)['id'],
      ]);
      expect(parsed.programs.first.source!.status, 'ENDED');
      expect(parsed.createdAt!.isUtc, isFalse);
    },
  );
  test(
    'public list/detail omit auth, sort, and unsupported public search',
    () async {
      final api = EditorPickFixtureApi();
      final service = EditorPickService(client: api);
      await service.fetchList(search: 'ignored', size: 5);
      await service.fetchDetail(api.items.first['id'] as String);
      expect(api.calls.first.path, ApiEndpoints.editorPicks);
      expect(api.calls.first.query, {'page': 0, 'size': 5});
      expect(api.calls.every((call) => !call.authorized), isTrue);
    },
  );
  test(
    'manager search, detail, and raw program options use authenticated requests',
    () async {
      final api = EditorPickFixtureApi();
      final service = EditorPickService(client: api);
      await service.fetchList(
        manager: true,
        search: '  편하게  ',
        page: 2,
        size: 10,
      );
      await service.fetchDetail(api.items.first['id'] as String, manager: true);
      await service.fetchProgramOptions(search: '프로그램');
      expect(api.calls.first.path, ApiEndpoints.managerEditorPicks);
      expect(api.calls.first.query, {'page': 2, 'size': 10, 'search': '편하게'});
      expect(api.calls.every((call) => call.authorized), isTrue);
      expect(api.calls.last.path, ApiEndpoints.programs);
      expect(api.calls, hasLength(3));
    },
  );
  for (final method in ['POST', 'PUT']) {
    for (final replaceImage in [false, true]) {
      if (method == 'POST' && !replaceImage) continue;
      test(
        '$method exact multipart part names and complete ordered payload; image=$replaceImage',
        () async {
          final api = EditorPickFixtureApi();
          final ids = [
            api.program(3)['id'] as String,
            api.program(1)['id'] as String,
          ];
          final result = await EditorPickService(client: api).save(
            id: method == 'PUT' ? api.items.first['id'] as String : null,
            title: '  제목  ',
            description: '  본문  ',
            programIds: ids,
            imagePath: replaceImage ? 'assets/default_profile_img.jpg' : null,
          );
          final write = api.writes.single;
          expect(write.method, method);
          expect(write.jsonField, 'editorPick');
          expect(write.fileField, 'image');
          expect(
            write.paths,
            replaceImage ? ['assets/default_profile_img.jpg'] : isEmpty,
          );
          expect(write.body, {
            'title': '제목',
            'description': '본문',
            'programIds': ids,
          });
          expect(result.programs.map((item) => item.source!.id), ids);
          expect(api.calls.single.authorized, isTrue);
        },
      );
    }
  }
  test(
    'delete accepts message-only success without parsing a data object',
    () async {
      final api = EditorPickFixtureApi();
      final id = api.items.first['id'] as String;
      await EditorPickService(client: api).delete(id);
      expect(api.deletedIds, [id]);
      expect(api.calls.single.path, ApiEndpoints.managerEditorPick(id));
      expect(api.calls.single.authorized, isTrue);
    },
  );
  for (final code in [
    'EP001',
    'EP002',
    'EP003',
    'I005',
    'I007',
    'G002',
    'G003',
    'G004',
    'A005',
  ]) {
    test('preserves API error $code and message', () async {
      final api = EditorPickFixtureApi()
        ..saveFailure = ApiException(
          statusCode: 400,
          code: code,
          message: '$code 서버 문구',
        );
      await expectLater(
        EditorPickService(client: api).delete('id'),
        throwsA(
          isA<ApiException>()
              .having((error) => error.code, 'code', code)
              .having((error) => error.message, 'message', '$code 서버 문구'),
        ),
      );
    });
  }
  test(
    'controller paginates then refreshes atomically while keeping loaded rows/count',
    () async {
      final api = EditorPickFixtureApi()..pageCap = 2;
      final controller = EditorPickListController(
        service: EditorPickService(client: api),
      );
      addTearDown(controller.dispose);
      await controller.load();
      await controller.load(more: true);
      expect(controller.items, hasLength(4));
      api.pending = Completer<void>();
      final refresh = controller.load(refresh: true);
      expect(controller.items, hasLength(4));
      expect(controller.total, 7);
      api.pending!.complete();
      await refresh;
      expect(controller.items, hasLength(2));
      expect(controller.total, 7);
    },
  );
  test('failed later page retains rows and retries the same page', () async {
    final api = EditorPickFixtureApi()..pageCap = 2;
    final controller = EditorPickListController(
      service: EditorPickService(client: api),
    );
    addTearDown(controller.dispose);
    await controller.load();
    api.failure = const ApiException(statusCode: 500, message: '목록 오류');
    await controller.load(more: true);
    expect(controller.items, hasLength(2));
    api.failure = null;
    await controller.load(more: true);
    expect(api.calls.map((call) => call.query!['page']), [0, 1, 1]);
    expect(controller.items, hasLength(4));
  });
  test(
    'search and account changes invalidate delayed management results',
    () async {
      final api = EditorPickFixtureApi()..pending = Completer<void>();
      final controller = EditorPickListController(
        service: EditorPickService(client: api),
        manager: true,
      );
      addTearDown(controller.dispose);
      final pending = controller.load();
      AuthState.instance.clear();
      controller.reset();
      api.pending!.complete();
      await pending;
      expect(controller.items, isEmpty);
      expect(controller.total, 0);
      await controller.load();
      expect(api.calls, hasLength(1));
    },
  );
  test(
    'scrap-state lookup reads IDs only, with no detail views or store replacement',
    () async {
      final api = EditorPickFixtureApi();
      final id = api.program(2)['id'] as String;
      api.scraps = {id};
      final result = await ScrapService(
        client: api,
      ).fetchScrappedIdsFor({id, api.program(3)['id'] as String});
      expect(result, {id});
      expect(api.calls.single.path, ApiEndpoints.myScraps);
      expect(api.calls.single.authorized, isTrue);
    },
  );
}
