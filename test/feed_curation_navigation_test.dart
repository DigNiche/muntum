import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/home/feed_screen.dart';
import 'package:muntum/screens/program_detail/components/program_curations_section.dart';
import 'package:muntum/screens/program_detail/program_detail_screen.dart';
import 'package:muntum/services/curation_service.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'support/curation_feed_fixture.dart';
import 'support/editor_pick_fixture.dart';

void main() {
  setUp(AuthState.instance.clear);
  tearDown(AuthState.instance.clear);
  setUpAll(() async {
    final font = FontLoader('SUIT');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/SUIT-$weight.ttf'));
    }
    await font.load();
  });

  Future<void> show(
    WidgetTester tester,
    _NavigationApi api, {
    double width = 390,
    double textScale = 1,
    bool nestedNavigator = false,
  }) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            bottomNavigationBar: nestedNavigator
                ? const SizedBox(
                    key: ValueKey('navigation-test-tab-bar'),
                    height: 70,
                  )
                : null,
            body: nestedNavigator
                ? Navigator(
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) => FeedScreen(
                        isActive: true,
                        service: EditorPickService(
                          client: EditorPickFixtureApi(count: 0),
                        ),
                        curationService: CurationService(client: api),
                      ),
                    ),
                  )
                : FeedScreen(
                    isActive: true,
                    service: EditorPickService(
                      client: EditorPickFixtureApi(count: 0),
                    ),
                    curationService: CurationService(client: api),
                  ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('manager sees why the feed heart is unavailable', (tester) async {
    AuthState.instance.replace(accessToken: 'token', role: 'MANAGER');
    final api = _NavigationApi();
    await show(tester, api);
    await tester.tap(find.byKey(const ValueKey('note-1-likes')));
    await tester.pumpAndSettle();
    expect(find.text('관리자는 좋아요를 누를 수 없어요.'), findsOneWidget);
    expect(api.mutations, isEmpty);
    expect(api.detailCalls, isEmpty);
  });

  testWidgets('feed heart updates immediately and rolls back on failure', (
    tester,
  ) async {
    AuthState.instance.replace(accessToken: 'token', role: 'AUDIENCE');
    final api = _NavigationApi()..pendingLike = Completer<void>();
    await show(tester, api);
    final heart = find.byKey(const ValueKey('note-1-likes'));
    await tester.tap(find.descendant(of: heart, matching: find.text('1')));
    await tester.pump();
    expect(
      find.descendant(of: heart, matching: find.text('2')),
      findsOneWidget,
    );
    await tester.tap(heart);
    await tester.pump();
    expect(api.mutations, hasLength(1));
    api.pendingLike!.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: heart, matching: find.text('1')),
      findsOneWidget,
    );
    expect(api.detailCalls, isEmpty);
  });

  testWidgets('feed heart likes and unlikes without opening the note', (
    tester,
  ) async {
    AuthState.instance.replace(accessToken: 'test-token', role: 'AUDIENCE');
    final api = _NavigationApi();
    await show(tester, api);
    final heart = find.byKey(const ValueKey('note-1-likes'));
    await tester.ensureVisible(heart);
    for (final count in ['2', '1']) {
      await tester.tap(heart);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: heart, matching: find.text(count)),
        findsOneWidget,
      );
      expect(find.byType(PublicCurationDetailScreen), findsNothing);
    }
    expect(api.detailCalls, isEmpty);
    expect(api.mutations, [
      'PUT /api/v1/curations/note-1/like',
      'DELETE /api/v1/curations/note-1/like',
    ]);
  });

  testWidgets(
    'note opens full API detail and header opens the linked program',
    (tester) async {
      final api = _NavigationApi();
      await show(tester, api);
      await tester.tap(find.text('공개 노트 1'));
      await tester.pumpAndSettle();
      expect(find.byType(PublicCurationDetailScreen), findsOneWidget);
      expect(find.text(_NavigationApi.fullContent), findsOneWidget);
      expect(api.detailCalls, [
        ApiEndpoints.programCuration('program-1', 'note-1'),
      ]);
      await tester.tap(
        find.byKey(const ValueKey('app-bar-trailing-hit-target')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ProgramDetailScreen), findsOneWidget);
      expect(
        tester
            .widget<ProgramDetailScreen>(find.byType(ProgramDetailScreen))
            .program
            .id,
        'program-1',
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(PublicCurationDetailScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(FeedScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('program tile opens program directly without opening a note', (
    tester,
  ) async {
    final api = _NavigationApi();
    await show(tester, api);
    await tester.tap(find.text('연결 프로그램 1'));
    await tester.pumpAndSettle();
    expect(find.byType(ProgramDetailScreen), findsOneWidget);
    expect(
      find.byType(PublicCurationDetailScreen, skipOffstage: false),
      findsNothing,
    );
    expect(api.detailCalls, isEmpty);
    expect(
      tester
          .widget<ProgramDetailScreen>(find.byType(ProgramDetailScreen))
          .program
          .id,
      'program-1',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('photo opens its note, not a program or a different curation', (
    tester,
  ) async {
    final api = _NavigationApi();
    api.items.first['images'] = List.generate(
      5,
      (index) => {
        'id': 'photo-$index',
        'imageUrl': 'https://cdn.example.com/note-$index.jpg',
        'displayOrder': index,
      },
    );
    await show(tester, api);
    await tester.tap(find.byKey(const ValueKey('note-1-photo-0')));
    await tester.pumpAndSettle();
    expect(find.byType(PublicCurationDetailScreen), findsOneWidget);
    expect(find.byType(ProgramDetailScreen), findsNothing);
    expect(api.detailCalls, hasLength(1));
    final gallery = find.byKey(const ValueKey('curation-detail-images'));
    final galleryState = tester.state<ScrollableState>(
      find.descendant(of: gallery, matching: find.byType(Scrollable)),
    );
    galleryState.position.jumpTo(galleryState.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('curation-detail-image-4')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'deleted note has an unavailable state rather than stale preview text',
    (tester) async {
      final api = _NavigationApi()
        ..detailFailure = const ApiException(
          statusCode: 404,
          code: 'CU001',
          message: '삭제된 노트',
        );
      await show(tester, api);
      await tester.tap(find.text('공개 노트 1'));
      await tester.pumpAndSettle();
      expect(find.text('삭제되었거나 조회할 수 없는 큐레이션입니다.'), findsOneWidget);
      expect(find.text('서버에서 전달한 큐레이션 본문 1'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('slow detail replaces preview with the full response', (
    tester,
  ) async {
    final api = _NavigationApi()..detailPending = Completer<void>();
    await show(tester, api);
    await tester.tap(find.text('공개 노트 1'));
    await tester.pumpAndSettle();
    expect(find.byType(PublicCurationDetailScreen), findsOneWidget);
    expect(find.text(_NavigationApi.fullContent), findsNothing);
    api.detailPending!.complete();
    await tester.pumpAndSettle();
    expect(find.text(_NavigationApi.fullContent), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'failed detail does not present the feed preview as a full note and can retry',
    (tester) async {
      final api = _NavigationApi()
        ..detailFailure = const ApiException(
          statusCode: 500,
          message: '상세 조회 오류',
        );
      await show(tester, api);
      await tester.tap(find.text('공개 노트 1'));
      await tester.pumpAndSettle();
      expect(find.text('상세 조회 오류'), findsOneWidget);
      expect(find.text('서버에서 전달한 큐레이션 본문 1'), findsNothing);
      api.detailFailure = null;
      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();
      expect(find.text(_NavigationApi.fullContent), findsOneWidget);
      expect(api.detailCalls, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'feed detail opens above the tab navigator and back restores the feed',
    (tester) async {
      await show(tester, _NavigationApi(), nestedNavigator: true);
      expect(
        find.byKey(const ValueKey('navigation-test-tab-bar')),
        findsOneWidget,
      );
      await tester.tap(find.text('공개 노트 1'));
      await tester.pumpAndSettle();
      expect(find.byType(PublicCurationDetailScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('navigation-test-tab-bar')),
        findsNothing,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(FeedScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('navigation-test-tab-bar')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 390.0, 430.0]) {
    testWidgets(
      'detail program action stays aligned and tappable at $width with enlarged text',
      (tester) async {
        await show(tester, _NavigationApi(), width: width, textScale: 1.5);
        await tester.tap(find.text('공개 노트 1'));
        await tester.pumpAndSettle();
        final programAction = find.byKey(
          const ValueKey('app-bar-trailing-hit-target'),
        );
        final leadingIcon = find.byWidgetPredicate(
          (widget) =>
              widget is SvgPicture &&
              widget.bytesLoader is SvgAssetLoader &&
              (widget.bytesLoader as SvgAssetLoader).assetName ==
                  'assets/icons/arrow_left.svg',
        );
        final trailingIcon = find.byWidgetPredicate(
          (widget) =>
              widget is SvgPicture &&
              widget.bytesLoader is SvgAssetLoader &&
              (widget.bytesLoader as SvgAssetLoader).assetName ==
                  'assets/icons/arrow_outward.svg',
        );
        expect(tester.getRect(leadingIcon).left, closeTo(20.w, .1));
        expect(width - tester.getRect(trailingIcon).right, closeTo(20.w, .1));
        final leadingSize = tester.getSize(leadingIcon);
        final trailingSize = tester.getSize(trailingIcon);
        // NavigationToolbar stretches the leading slot vertically; both SVGs
        // have square view boxes and must paint the same square icon size.
        final paintedIconSize = math.min(leadingSize.width, leadingSize.height);
        expect(trailingSize.width, closeTo(paintedIconSize, .1));
        expect(trailingSize.height, closeTo(paintedIconSize, .1));
        expect(
          tester.getCenter(programAction).dy,
          closeTo(tester.getCenter(find.text('연결 프로그램 1')).dy, 1),
        );
        expect(tester.getRect(programAction).right, lessThanOrEqualTo(width));
        // Tap beyond the visible 24-unit icon, inside its larger hit target.
        await tester.tapAt(tester.getCenter(programAction) - Offset(24.w, 0));
        await tester.pumpAndSettle();
        expect(find.byType(ProgramDetailScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

class _NavigationApi extends CurationFeedFixtureApi {
  _NavigationApi() : super(count: 1);
  static const fullContent = '미리보기에 없는 전체 큐레이션 본문입니다.\n서버의 상세 내용을 끝까지 표시합니다.';
  Completer<void>? pendingLike;
  final mutations = <String>[];

  @override
  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
    bool authorized = false,
  }) async {
    mutations.add('PUT $path');
    await pendingLike?.future;
    return {
      'data': {'count': 2, 'liked': true},
    };
  }

  @override
  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    mutations.add('DELETE $path');
    return {
      'data': {'count': 1, 'liked': false},
    };
  }

  final detailCalls = <String>[];
  Completer<void>? detailPending;
  Object? detailFailure;

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    if (path == ApiEndpoints.programCuration('program-1', 'note-1')) {
      detailCalls.add(path);
      await detailPending?.future;
      if (detailFailure != null) throw detailFailure!;
      return {
        'data': {
          ...items.first,
          'programId': 'program-1',
          'content': fullContent,
        },
      };
    }
    return super.get(
      path,
      queryParameters: queryParameters,
      authorized: authorized,
    );
  }
}
