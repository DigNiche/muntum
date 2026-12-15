import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/components/retrying_network_image.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/home/components/feed/curator_feed_card.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_card.dart';
import 'package:muntum/screens/home/editor_pick_detail_screen.dart';
import 'package:muntum/screens/home/editor_pick_list_screen.dart';
import 'package:muntum/screens/home/feed_screen.dart';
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
    WidgetTester tester, {
    CurationFeedFixtureApi? notes,
    EditorPickFixtureApi? picks,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool withTabBar = false,
  }) async {
    tester.view.physicalSize = size;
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
            bottomNavigationBar: withTabBar
                ? SizedBox(
                    key: const ValueKey('feed-test-tab-bar'),
                    height: 84.h,
                  )
                : null,
            body: FeedScreen(
              isActive: true,
              service: EditorPickService(
                client: picks ?? EditorPickFixtureApi(),
              ),
              curationService: CurationService(
                client: notes ?? CurationFeedFixtureApi(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openList(WidgetTester tester) async {
    final carousel = find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.right,
        )
        .first;
    final state = tester.state<ScrollableState>(carousel);
    state.position.jumpTo(state.position.maxScrollExtent);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('editor-picks-see-all')));
    await tester.pumpAndSettle();
  }

  for (final width in [320.0, 390.0, 430.0]) {
    testWidgets('last note leaves 87h above the tab bar at width $width', (
      tester,
    ) async {
      await show(tester, size: Size(width, 844), withTabBar: true);
      final list = find.byKey(const PageStorageKey('feed-content'));
      final scrollable = find
          .descendant(of: list, matching: find.byType(Scrollable))
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      final lastNote = tester.getRect(
        find.byKey(const ValueKey('feed-note-note-3')),
      );
      final tabBar = tester.getRect(
        find.byKey(const ValueKey('feed-test-tab-bar')),
      );
      // The one-pixel note divider is inside the content, before its bottom padding.
      expect(tabBar.top - lastNote.bottom - 1, closeTo(87.h, .1));
      expect(tester.getRect(list).bottom, closeTo(tabBar.top, .1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('renders both APIs without old Figma copy or empty photo slots', (
    tester,
  ) async {
    final notes = CurationFeedFixtureApi();
    final picks = EditorPickFixtureApi();
    await show(tester, notes: notes, picks: picks);
    expect(notes.calls.single, (authorized: false, page: 0, size: 20));
    expect(picks.calls.single.authorized, isFalse);
    expect(find.text('공개 노트 1'), findsOneWidget);
    expect(find.text('이초홍'), findsNothing);
    expect(find.text('작성일 26.12.14'), findsWidgets);
    expect(find.byType(SkeletonBlock), findsNothing);
    expect(find.byKey(const ValueKey('note-1-photo-0')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cover, full list and detail share the API service', (
    tester,
  ) async {
    final picks = EditorPickFixtureApi();
    await show(tester, picks: picks);
    await openList(tester);
    expect(find.byType(EditorPickListScreen), findsOneWidget);
    await tester.tap(find.byType(EditorPickCard).first);
    await tester.pumpAndSettle();
    expect(find.byType(EditorPickDetailScreen), findsOneWidget);
    expect(
      find.text(picks.items.first['description'] as String),
      findsOneWidget,
    );
    expect(
      picks.calls.where(
        (call) => call.path.endsWith(picks.items.first['id'] as String),
      ),
      hasLength(1),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EditorPickListScreen), findsOneWidget);
  });

  testWidgets(
    'API photos and program thumbnails retain their layout with distinct actions',
    (tester) async {
      final notes = CurationFeedFixtureApi(count: 1);
      notes.items.first['images'] = [
        {
          'id': '2',
          'imageUrl': 'cdn.example.com/second.jpg',
          'displayOrder': 2,
        },
        {'id': '1', 'imageUrl': 'cdn.example.com/first.jpg', 'displayOrder': 1},
      ];
      (notes.items.first['program'] as Map)['thumbnailUrl'] =
          'cdn.example.com/program.jpg';
      await show(tester, picks: EditorPickFixtureApi(count: 0), notes: notes);
      final card = find.byType(CuratorFeedCard);
      final post = tester.widget<CuratorFeedCard>(card).post;
      expect(post.imageUrls, [
        'https://cdn.example.com/first.jpg',
        'https://cdn.example.com/second.jpg',
      ]);
      expect(
        tester.getSize(find.byKey(const ValueKey('note-1-photo-0'))),
        const Size(80, 107),
      );
      expect(
        tester
            .widgetList<RetryingNetworkImage>(find.byType(RetryingNetworkImage))
            .map((image) => image.url),
        contains('https://cdn.example.com/program.jpg'),
      );
      expect(tester.widget<CuratorFeedCard>(card).onNoteTap, isNotNull);
      expect(tester.widget<CuratorFeedCard>(card).onProgramTap, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 390.0, 430.0]) {
    for (final imageCount in [1, 4, 5]) {
      testWidgets(
        'photos retain horizontal browsing but vertical input stays vertical with $imageCount images at width $width',
        (tester) async {
          final notes = CurationFeedFixtureApi();
          notes.items.first['images'] = List.generate(
            imageCount,
            (index) => {
              'id': 'image-$index',
              'imageUrl': 'https://cdn.example.com/photo-$index.jpg',
              'displayOrder': index,
            },
          );
          await show(
            tester,
            notes: notes,
            picks: EditorPickFixtureApi(count: 0),
            size: Size(width, 844),
          );
          final card = find.byKey(const ValueKey('feed-note-note-1'));
          final photo = find.byKey(const ValueKey('note-1-photo-0'));
          final initialLeft = tester.getTopLeft(photo).dx;
          final post = tester.widget<CuratorFeedCard>(card).post;
          expect(post.imageUrls, hasLength(imageCount));
          expect(tester.getSize(photo), Size(80.w, 107.h));
          final feed = find.byKey(const PageStorageKey('feed-content'));
          final feedState = tester.state<ScrollableState>(
            find.descendant(of: feed, matching: find.byType(Scrollable)).first,
          );
          final initialOffset = feedState.position.pixels;
          await tester.drag(photo, const Offset(-25, -140));
          await tester.pumpAndSettle();
          expect(feedState.position.pixels, greaterThan(initialOffset));
          expect(tester.getTopLeft(photo).dx, closeTo(initialLeft, .1));
          feedState.position.jumpTo(0);
          await tester.pumpAndSettle();

          // A trackpad/wheel often reports a little horizontal noise while
          // scrolling vertically. The nested gallery must not consume it.
          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: tester.getCenter(photo),
              scrollDelta: const Offset(6, 100),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.getTopLeft(photo).dx,
            closeTo(initialLeft, .1),
            reason: 'vertical wheel input must not move photos horizontally',
          );
          expect(feedState.position.pixels, greaterThan(0));
          feedState.position.jumpTo(0);
          await tester.pumpAndSettle();

          final trackpad = await tester.createGesture(
            kind: PointerDeviceKind.trackpad,
          );
          final location = tester.getCenter(photo);
          await trackpad.panZoomStart(location);
          await trackpad.panZoomUpdate(location, pan: const Offset(-25, -100));
          await tester.pump();
          await trackpad.panZoomUpdate(location, pan: const Offset(-35, -180));
          await tester.pump();
          // Later sideways drift must not switch an active vertical gesture.
          await trackpad.panZoomUpdate(location, pan: const Offset(-160, -185));
          await tester.pump();
          expect(
            tester.getTopLeft(photo).dx,
            closeTo(initialLeft, .1),
            reason: 'vertical trackpad pan must not move photos horizontally',
          );
          expect(feedState.position.pixels, greaterThan(0));
          await trackpad.panZoomEnd();
          await tester.pumpAndSettle();
          feedState.position.jumpTo(0);
          await tester.pumpAndSettle();

          if (imageCount > 4) {
            await tester.drag(photo, const Offset(-150, 0));
            await tester.pumpAndSettle();
            expect(tester.getTopLeft(photo).dx, lessThan(initialLeft));
            final lastPhoto = find.byKey(const ValueKey('note-1-photo-4'));
            expect(lastPhoto, findsOneWidget);
            expect(
              tester.getRect(lastPhoto).right,
              lessThanOrEqualTo(width - 20.w + .1),
            );
            expect(feedState.position.pixels, closeTo(0, .1));
            final galleryState = tester.state<ScrollableState>(
              find.descendant(of: card, matching: find.byType(Scrollable)),
            );
            galleryState.position.jumpTo(0);
            await tester.pumpAndSettle();
            await tester.sendEventToBinding(
              PointerScrollEvent(
                position: tester.getCenter(photo),
                scrollDelta: const Offset(70, 6),
              ),
            );
            await tester.pumpAndSettle();
            expect(galleryState.position.pixels, greaterThan(0));
            expect(feedState.position.pixels, closeTo(0, .1));

            galleryState.position.jumpTo(0);
            await tester.pumpAndSettle();
            final horizontalTrackpad = await tester.createGesture(
              kind: PointerDeviceKind.trackpad,
            );
            final photoCenter = tester.getCenter(photo);
            await horizontalTrackpad.panZoomStart(photoCenter);
            await horizontalTrackpad.panZoomUpdate(
              photoCenter,
              pan: const Offset(-100, -25),
            );
            await tester.pump();
            await horizontalTrackpad.panZoomUpdate(
              photoCenter,
              pan: const Offset(-160, -35),
            );
            await tester.pump();
            expect(galleryState.position.pixels, greaterThan(0));
            expect(feedState.position.pixels, closeTo(0, .1));
            await horizontalTrackpad.panZoomEnd();
            await tester.pumpAndSettle();

            galleryState.position.jumpTo(0);
            await tester.pumpAndSettle();
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
            await tester.sendEventToBinding(
              PointerScrollEvent(
                kind: PointerDeviceKind.mouse,
                position: tester.getCenter(photo),
                scrollDelta: const Offset(0, 70),
              ),
            );
            await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
            await tester.pumpAndSettle();
            expect(galleryState.position.pixels, greaterThan(0));
            expect(feedState.position.pixels, closeTo(0, .1));
          }
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({
          TargetPlatform.iOS,
          TargetPlatform.android,
        }),
      );
    }
  }

  testWidgets(
    'refresh retains notes and editor covers until replacement arrives',
    (tester) async {
      final notes = CurationFeedFixtureApi(count: 1);
      final picks = EditorPickFixtureApi(count: 1);
      await show(tester, notes: notes, picks: picks);
      notes.items.first['tagline'] = '새 노트';
      notes.pending = Completer<void>();
      picks.pending = Completer<void>();
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
      expect(find.text('공개 노트 1'), findsOneWidget);
      expect(find.byType(EditorPickCard), findsOneWidget);
      expect(find.byType(SkeletonBlock), findsNothing);
      notes.pending!.complete();
      picks.pending!.complete();
      await refresh;
      await tester.pumpAndSettle();
      expect(find.text('새 노트'), findsOneWidget);
      expect(notes.calls, hasLength(2));
      expect(picks.calls, hasLength(2));
    },
  );

  testWidgets('pagination failure retains rows and retries the same page', (
    tester,
  ) async {
    final notes = CurationFeedFixtureApi(count: 3)..pageCap = 2;
    await show(tester, notes: notes, picks: EditorPickFixtureApi(count: 0));
    notes.failure = const ApiException(message: '페이지 오류');
    final more = find.byKey(const ValueKey('curation-feed-more'));
    await tester.ensureVisible(more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('공개 노트 1'), findsOneWidget);
    expect(find.textContaining('페이지 오류'), findsOneWidget);
    notes.failure = null;
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(notes.calls.map((call) => call.page), [0, 1, 1]);
    expect(find.text('공개 노트 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty and failed feeds are distinct and allow refresh', (
    tester,
  ) async {
    final notes = CurationFeedFixtureApi(count: 0)
      ..failure = const ApiException(message: '공개 피드 오류');
    final picks = EditorPickFixtureApi(count: 0);
    await show(tester, notes: notes, picks: picks);
    expect(find.textContaining('공개 피드 오류'), findsOneWidget);
    expect(find.byKey(const ValueKey('curation-feed-empty')), findsNothing);
    notes.failure = null;
    await tester.tap(find.byKey(const ValueKey('curation-feed-more')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('curation-feed-empty')), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(notes.calls, hasLength(3));
    expect(picks.calls, hasLength(2));
  });

  testWidgets('logout discards a pending personalized response', (
    tester,
  ) async {
    AuthState.instance.replace(
      accessToken: 'old',
      userId: 'old',
      role: 'AUDIENCE',
    );
    final notes = CurationFeedFixtureApi(count: 1);
    notes.pending = Completer<void>();
    final old = notes.pending!;
    await show(tester, notes: notes, picks: EditorPickFixtureApi(count: 0));
    notes.pending = null;
    notes.items.first['tagline'] = '게스트의 공개 노트';
    AuthState.instance.clear();
    await tester.pumpAndSettle();
    old.complete();
    await tester.pumpAndSettle();
    expect(notes.calls.map((call) => call.authorized), [true, false]);
    expect(find.text('게스트의 공개 노트'), findsOneWidget);
    expect(find.text('공개 노트 1'), findsNothing);
  });

  for (final size in [
    const Size(320, 640),
    const Size(390, 844),
    const Size(1024, 1366),
  ]) {
    testWidgets('feed, list and detail fit $size with enlarged text', (
      tester,
    ) async {
      await show(tester, size: size, textScale: 1.5);
      expect(tester.takeException(), isNull);
      await openList(tester);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(EditorPickCard).first);
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
