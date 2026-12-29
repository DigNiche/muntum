import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/app_refresh_indicator.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/cards/map_horizontal_card.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_image_field.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_card.dart';
import 'package:muntum/screens/home/components/feed/curator_feed_card.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_load_state.dart';
import 'package:muntum/components/page_header.dart';
import 'package:muntum/screens/home/editor_pick_detail_screen.dart';
import 'package:muntum/screens/home/editor_pick_list_screen.dart';
import 'package:muntum/screens/home/feed_screen.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_edit_screen.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_manage_screen.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/services/curation_service.dart';
import 'package:muntum/services/scrap_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'support/editor_pick_fixture.dart';
import 'support/curation_feed_fixture.dart';

void main() {
  setUp(
    () => AuthState.instance.replace(
      accessToken: 'fixture',
      userId: 'viewer',
      role: 'MANAGER',
    ),
  );
  tearDown(AuthState.instance.clear);
  Future<void> show(WidgetTester tester, Widget child) async {
    if (child is FeedScreen) {
      child = FeedScreen(
        isActive: child.isActive,
        service: child.service,
        curationService:
            child.curationService ??
            CurationService(client: CurationFeedFixtureApi()),
      );
    }
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'detail pins the back button and fades only at the top boundary',
    (tester) async {
      await show(
        tester,
        EditorPickDetailScreen(
          pick: EditorPickData(
            id: 'scroll',
            title: '에디터픽',
            description: List.filled(50, '소개').join('\n'),
          ),
        ),
      );
      final bar = find.byType(AppBarWidget);
      expect(find.text('에디터픽').hitTestable(), findsOneWidget);
      final origin = tester.getTopLeft(bar);
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      double opacity() {
        final box = tester.widget<DecoratedBox>(
          find.ancestor(of: bar, matching: find.byType(DecoratedBox)).first,
        );
        return (box.decoration as BoxDecoration).color!.a;
      }

      expect(opacity(), 0);
      scroll.jumpTo(120);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(opacity(), closeTo(0.5, 0.02));
      await tester.pump(const Duration(milliseconds: 100));
      expect(opacity(), 1);
      scroll.jumpTo(1);
      await tester.pumpAndSettle();
      expect(opacity(), 1);
      expect(tester.getTopLeft(bar), origin);
      scroll.jumpTo(0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(opacity(), closeTo(0.5, 0.02));
      await tester.pump(const Duration(milliseconds: 100));
      expect(opacity(), 0);
    },
  );

  for (final role in ['CURATOR', 'AUDIENCE', 'guest']) {
    testWidgets('$role cannot load manager list or open create flow', (
      tester,
    ) async {
      AuthState.instance.replace(
        accessToken: role == 'guest' ? null : 'fixture',
        role: role,
      );
      final api = EditorPickFixtureApi();
      await show(
        tester,
        EditorPickManageScreen(service: EditorPickService(client: api)),
      );
      expect(api.calls, isEmpty);
      expect(find.text('관리자만 이용할 수 있어요.'), findsOneWidget);
      expect(find.byTooltip('에디터픽 추가'), findsNothing);
    });
  }
  testWidgets(
    'guest feed uses actual public list without inventing count badges',
    (tester) async {
      AuthState.instance.clear();
      final api = EditorPickFixtureApi();
      await show(
        tester,
        FeedScreen(isActive: true, service: EditorPickService(client: api)),
      );
      expect(find.byType(EditorPickCard), findsWidgets);
      expect(api.calls.single.authorized, isFalse);
      expect(api.calls.single.query, {'page': 0, 'size': 5});
      expect(
        tester
            .widget<EditorPickCard>(find.byType(EditorPickCard).first)
            .pick
            .programCount,
        isNull,
      );
    },
  );
  testWidgets(
    'empty feed removes the full editor-pick section without leaving a gap',
    (tester) async {
      final api = EditorPickFixtureApi(count: 0);
      await show(
        tester,
        FeedScreen(isActive: true, service: EditorPickService(client: api)),
      );
      expect(
        find.byKey(const ValueKey('feed-editor-pick-section')),
        findsNothing,
      );
      expect(find.byType(EditorPickLoadState), findsNothing);
      expect(find.text('등록된 에디터픽이 없어요.'), findsNothing);
      expect(find.text('에디터픽 전체보기'), findsNothing);
      expect(find.byType(CuratorFeedCard), findsWidgets);
      expect(
        tester.getTopLeft(find.byType(CuratorFeedCard).first).dy,
        tester.getBottomLeft(find.byType(PageHeader)).dy,
      );
      expect(
        tester
            .widgetList<Divider>(find.byType(Divider))
            .every((d) => d.thickness != 8),
        isTrue,
      );
    },
  );

  testWidgets(
    'empty API data hides the section while public notes remain visible',
    (tester) async {
      final api = EditorPickFixtureApi(count: 0);
      await show(
        tester,
        FeedScreen(isActive: true, service: EditorPickService(client: api)),
      );
      expect(
        find.byKey(const ValueKey('feed-editor-pick-section')),
        findsNothing,
      );
      expect(find.byType(CuratorFeedCard), findsWidgets);
      expect(api.calls, hasLength(1));
    },
  );

  testWidgets(
    'feed refresh retains section visibility until replacement data arrives',
    (tester) async {
      final api = EditorPickFixtureApi(count: 0);
      await show(
        tester,
        FeedScreen(isActive: true, service: EditorPickService(client: api)),
      );
      api.items.add(api.detail(1));
      api.pending = Completer<void>();
      final populate = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
      expect(
        find.byKey(const ValueKey('feed-editor-pick-section')),
        findsNothing,
      );
      expect(find.byType(SkeletonBlock), findsNothing);
      api.pending!.complete();
      await populate;
      await tester.pumpAndSettle();
      expect(find.byType(EditorPickCard), findsOneWidget);
      api.items.clear();
      api.pending = Completer<void>();
      final clear = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
      expect(find.byType(EditorPickCard), findsOneWidget);
      api.pending!.complete();
      await clear;
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('feed-editor-pick-section')),
        findsNothing,
      );
      expect(find.byType(CuratorFeedCard), findsWidgets);
    },
  );

  testWidgets(
    'initial API failure keeps retry rather than claiming the feed is empty',
    (tester) async {
      final api = EditorPickFixtureApi()
        ..failure = const ApiException(message: '조회 오류');
      await show(
        tester,
        FeedScreen(isActive: true, service: EditorPickService(client: api)),
      );
      expect(
        find.byKey(const ValueKey('feed-editor-pick-section')),
        findsOneWidget,
      );
      expect(find.textContaining('다시 시도'), findsOneWidget);
      expect(find.text('등록된 에디터픽이 없어요.'), findsNothing);
      api.failure = null;
      api.items.clear();
      await tester.tap(find.textContaining('다시 시도'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('feed-editor-pick-section')),
        findsNothing,
      );
    },
  );

  testWidgets('fully empty feed remains pull-to-refresh capable', (
    tester,
  ) async {
    final api = EditorPickFixtureApi(count: 0);
    await show(
      tester,
      FeedScreen(
        isActive: true,
        curationService: CurationService(
          client: CurationFeedFixtureApi(count: 0),
        ),
        service: EditorPickService(client: api),
      ),
    );
    expect(
      find.byKey(const ValueKey('feed-editor-pick-section')),
      findsNothing,
    );
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(api.calls, hasLength(2));
    expect(
      find.byKey(const ValueKey('feed-editor-pick-section')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'public detail fetches selected ID and retains zero-program article',
    (tester) async {
      AuthState.instance.clear();
      final api = EditorPickFixtureApi();
      api.items.first['programs'] = <Object>[];
      final id = api.items.first['id'] as String;
      await show(
        tester,
        EditorPickDetailScreen(
          pick: EditorPickData(id: id, title: '목록 제목', hasDetails: false),
          service: EditorPickService(client: api),
        ),
      );
      expect(find.text('공개 가능한 프로그램이 없어요.'), findsOneWidget);
      expect(
        find.text(api.items.first['description'] as String),
        findsOneWidget,
      );
      expect(api.calls, hasLength(1));
      expect(api.calls.single.authorized, isFalse);
    },
  );
  testWidgets(
    'API detail uses reusable navigable program cards and reads viewer scraps separately',
    (tester) async {
      final api = EditorPickFixtureApi();
      final id = api.items.first['id'] as String;
      final detail = EditorPickData(id: id, title: '목록 제목', hasDetails: false);
      await show(
        tester,
        EditorPickDetailScreen(
          pick: detail,
          service: EditorPickService(client: api),
          scrapService: ScrapService(client: api),
        ),
      );
      expect(find.byType(MapHorizontalCard), findsNWidgets(3));
      expect(
        tester
            .widget<MapHorizontalCard>(find.byType(MapHorizontalCard).first)
            .enableScrap,
        isTrue,
      );
      expect(
        api.calls.where((call) => call.path.contains('/scraps/')),
        hasLength(1),
      );
      expect(api.writes, isEmpty);
    },
  );
  testWidgets('manager title search is server-backed and trimmed', (
    tester,
  ) async {
    final api = EditorPickFixtureApi();
    await show(
      tester,
      EditorPickManageScreen(service: EditorPickService(client: api)),
    );
    await tester.tap(find.byTooltip('에디터픽 검색'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  에디터픽 2  ');
    await tester.pump(const Duration(milliseconds: 351));
    await tester.pumpAndSettle();
    expect(api.calls.last.query!['search'], '에디터픽 2');
    expect(find.text('1개'), findsOneWidget);
    expect(find.text('에디터픽 2'), findsOneWidget);
  });
  testWidgets(
    'direct editor read is blocked on logout and ignores delayed detail',
    (tester) async {
      final api = EditorPickFixtureApi()..pendingDetail = Completer<void>();
      await show(
        tester,
        EditorPickEditScreen(
          editorPickId: api.items.first['id'] as String,
          editorService: EditorPickService(client: api),
        ),
      );
      AuthState.instance.clear();
      api.pendingDetail!.complete();
      await tester.pumpAndSettle();
      expect(find.text('관리자만 이용할 수 있어요.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'delete is cancelled without mutation, then confirmed deletion updates count',
    (tester) async {
      final api = EditorPickFixtureApi();
      await show(
        tester,
        EditorPickManageScreen(service: EditorPickService(client: api)),
      );
      await tester.tap(find.byTooltip('에디터픽 더보기').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(api.deletedIds, isEmpty);
      await tester.tap(find.byTooltip('에디터픽 더보기').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제'));
      await tester.pumpAndSettle();
      expect(api.deletedIds, hasLength(1));
      expect(find.text('6개'), findsOneWidget);
    },
  );
  for (final empty in [false, true]) {
    testWidgets(
      'public ${empty ? 'empty' : 'short'} list refresh retains data and supports pulling',
      (tester) async {
        final api = EditorPickFixtureApi(count: empty ? 0 : 1);
        await show(
          tester,
          EditorPickListScreen(
            service: EditorPickService(client: api),
            onBack: () {},
            onPickTap: (_) {},
          ),
        );
        final count = api.calls.length;
        api.pending = Completer<void>();
        await tester.drag(
          find
              .descendant(
                of: find.byType(AppRefreshIndicator),
                matching: find.byType(Scrollable),
              )
              .first,
          const Offset(0, 500),
        );
        for (var frame = 0; frame < 10; frame++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(api.calls.length, count + 1);
        expect(find.byType(SkeletonBlock), findsNothing);
        if (!empty) expect(find.byType(EditorPickCard), findsOneWidget);
        api.pending!.complete();
        await tester.pumpAndSettle();
        expect(find.byType(RefreshProgressIndicator), findsNothing);
      },
    );
  }
  testWidgets(
    'server EP003 message is displayed verbatim on failed save without losing fields',
    (tester) async {
      final api = EditorPickFixtureApi()
        ..imageUrl = 'https://example.invalid/cover.jpg';
      api.saveFailure = const ApiException(
        statusCode: 400,
        code: 'EP003',
        message: '숨김 또는 삭제된 프로그램은 에디터픽에 연결할 수 없습니다',
      );
      await show(
        tester,
        EditorPickEditScreen(
          editorPickId: api.items.first['id'] as String,
          editorService: EditorPickService(client: api),
        ),
      );
      await tester.ensureVisible(find.text('저장하기'));
      await tester.tap(find.text('저장하기'));
      await tester.pumpAndSettle();
      expect(find.text('숨김 또는 삭제된 프로그램은 에디터픽에 연결할 수 없습니다'), findsOneWidget);
      expect(api.writes.single.paths, isEmpty);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        api.items.first['title'],
      );
    },
  );

  testWidgets(
    'pending create blocks duplicate submits and clears the local image on account change',
    (tester) async {
      final api = EditorPickFixtureApi()..pendingSave = Completer<void>();
      final source = File('assets/default_profile_img.jpg').absolute.path;
      await show(
        tester,
        EditorPickEditScreen(
          editorService: EditorPickService(client: api),
          imagePicker: EditorPickFixturePicker(source),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('editor-pick-add-image')));
      for (var attempt = 0; attempt < 100; attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (!tester
            .widget<EditorPickImageField>(find.byType(EditorPickImageField))
            .isPicking) {
          break;
        }
      }
      await tester.enterText(find.byType(TextField).first, '등록 제목');
      await tester.enterText(find.byType(TextField).last, '등록 설명');
      await tester.ensureVisible(find.text('프로그램 추가'));
      await tester.tap(find.text('프로그램 추가'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('프로그램 1'));
      await tester.pumpAndSettle();
      final submit = tester
          .widget<ButtonSolid>(
            find.byWidgetPredicate(
              (widget) => widget is ButtonSolid && widget.text == '등록하기',
            ),
          )
          .onTap!;
      submit();
      submit();
      await tester.pump();
      expect(api.writes, hasLength(1));
      AuthState.instance.replace(
        accessToken: 'other',
        userId: 'other-viewer',
        role: 'MANAGER',
      );
      await tester.pump();
      expect(
        tester
            .widget<EditorPickImageField>(find.byType(EditorPickImageField))
            .imagePath,
        isNull,
      );
      api.pendingSave!.complete();
      await tester.pumpAndSettle();
      expect(File(source).existsSync(), isTrue);
    },
  );
}
