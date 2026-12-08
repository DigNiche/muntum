import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/data/feed_preview_data.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/curator_feed_card.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_card.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_carousel.dart';
import 'package:muntum/screens/home/components/feed/feed_image_slot.dart';
import 'package:muntum/screens/home/components/feed/feed_program_tile.dart';
import 'package:muntum/screens/home/editor_pick_detail_screen.dart';
import 'package:muntum/screens/home/editor_pick_list_screen.dart';
import 'package:muntum/screens/home/feed_screen.dart';

const _tabBarKey = ValueKey('test-tab-bar');

Future<void> _pumpFeed(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ScreenUtilPlusInit(
      designSize: const Size(390, 844),
      builder: (_, _) => RepaintBoundary(
        key: const ValueKey('feed-preview-capture'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const Scaffold(
            body: FeedScreen(isActive: true),
            bottomNavigationBar: SizedBox(key: _tabBarKey, height: 84),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openList(WidgetTester tester) async {
  final carousel = find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
      )
      .first;
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('editor-picks-see-all')),
    500,
    scrollable: carousel,
  );
  final scrollState = tester.state<ScrollableState>(carousel);
  scrollState.position.jumpTo(scrollState.position.maxScrollExtent);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('editor-picks-see-all')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final font = FontLoader('SUIT');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/SUIT-$weight.ttf'));
    }
    await font.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  Future<void> capture(WidgetTester tester, String name) async {
    if (Platform.environment['MUNTUM_FEED_CAPTURE'] != '1') return;
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('feed-preview-capture')),
      );
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '/tmp/muntum-feed-$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets(
    'renders Figma text and image dimensions without images or skeletons',
    (tester) async {
      await _pumpFeed(tester);
      expect(find.text('피드'), findsOneWidget);
      expect(find.text('전체'), findsNothing);
      expect(find.byType(Image), findsNothing);
      expect(find.byType(SkeletonBlock), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final cover = find.byKey(const ValueKey('feed-pick-relaxed-exhibitions'));
      expect(tester.getSize(cover), const Size(330, 248));
      expect(
        find.text(FeedPreviewData.editorPicks.first.title),
        findsOneWidget,
      );
      expect(
        find.text(FeedPreviewData.curatorPosts.first.title),
        findsOneWidget,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('kaws-note-photo-0'))),
        const Size(80, 107),
      );
      expect(find.byType(FeedImageSlot), findsWidgets);
      await capture(tester, 'main');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cover opens its detail without tab bar and back returns to feed',
    (tester) async {
      await _pumpFeed(tester);
      await tester.tap(
        find.byKey(const ValueKey('feed-pick-relaxed-exhibitions')),
      );
      await tester.pumpAndSettle();
      final screen = tester.widget<EditorPickDetailScreen>(
        find.byType(EditorPickDetailScreen),
      );
      expect(screen.pick.id, 'relaxed-exhibitions');
      expect(
        find.text(FeedPreviewData.editorPicks.first.detailTitle!),
        findsOneWidget,
      );
      expect(find.byType(FeedProgramTile), findsNWidgets(4));
      expect(find.byKey(_tabBarKey), findsNothing);
      expect(find.byType(Image), findsNothing);
      await capture(tester, 'detail');
      expect(
        tester.widget<AppBarWidget>(find.byType(AppBarWidget)).leadingIcon,
        'arrow_left.svg',
      );
      await tester.tapAt(
        tester.getTopLeft(find.byType(AppBarWidget)) + const Offset(24, 32),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EditorPickDetailScreen), findsNothing);
      expect(find.text('피드'), findsOneWidget);
      expect(find.byKey(_tabBarKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'see-all retains tab bar, shares covers, and returns to list from detail',
    (tester) async {
      await _pumpFeed(tester);
      await _openList(tester);
      expect(find.byType(EditorPickListScreen), findsOneWidget);
      expect(find.byKey(_tabBarKey), findsOneWidget);
      final cover = find.byKey(const ValueKey('list-pick-relaxed-exhibitions'));
      await capture(tester, 'list');
      expect(tester.getSize(cover).width, 350);
      expect(tester.getSize(cover).height, closeTo(350 * 248 / 330, .01));
      await tester.tap(cover);
      await tester.pumpAndSettle();
      expect(find.byType(EditorPickDetailScreen), findsOneWidget);
      expect(find.byKey(_tabBarKey), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(EditorPickListScreen), findsOneWidget);
      expect(find.byKey(_tabBarKey), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(EditorPickListScreen), findsNothing);
      expect(find.text('피드'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'curator profile, content, photos, program and heart have no tap actions',
    (tester) async {
      for (final post in FeedPreviewData.curatorPosts) {
        await tester.pumpWidget(
          ScreenUtilPlusInit(
            designSize: const Size(390, 844),
            builder: (_, _) => MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(child: CuratorFeedCard(post: post)),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final card = find.byType(CuratorFeedCard);
        final clickable = find.descendant(
          of: card,
          matching: find.byWidgetPredicate(
            (w) =>
                (w is GestureDetector &&
                    (w.onTap != null || w.onLongPress != null)) ||
                (w is InkWell && w.onTap != null),
          ),
        );
        expect(clickable, findsNothing);
        for (final label in [
          post.author,
          post.title,
          post.program.title,
          '${post.likeCount}',
        ]) {
          final target = find.text(label);
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(find.byType(CuratorFeedCard), findsOneWidget);
          expect(find.text('${post.likeCount}'), findsOneWidget);
        }
        expect(find.byType(Image), findsNothing);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'widgets accept replacement data without Figma fixture dependencies',
    (tester) async {
      const customPick = EditorPickData(
        id: 'replacement',
        title: '새 제목',
        programCount: 2,
        description: '새 설명',
      );
      await tester.pumpWidget(
        ScreenUtilPlusInit(
          designSize: const Size(390, 844),
          builder: (_, _) => const MaterialApp(
            home: Scaffold(
              body: FeedScreen(
                isActive: false,
                editorPicks: [customPick],
                curatorPosts: [],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<EditorPickCarousel>(find.byType(EditorPickCarousel))
            .picks,
        [customPick],
      );
      expect(find.byType(CuratorFeedCard), findsNothing);
      await tester.tap(find.byType(EditorPickCard));
      await tester.pumpAndSettle();
      expect(find.text('새 제목'), findsOneWidget);
      expect(find.text('새 설명'), findsOneWidget);
      expect(find.text(FeedPreviewData.editorPicks.first.title), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final size in [
    const Size(320, 640),
    const Size(390, 844),
    const Size(1024, 1366),
  ]) {
    testWidgets('feed, list, and detail fit $size with enlarged text', (
      tester,
    ) async {
      await _pumpFeed(tester, size: size, textScale: 1.5);
      expect(tester.takeException(), isNull);
      await _openList(tester);
      expect(find.byType(EditorPickListScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(EditorPickCard).first);
      await tester.pumpAndSettle();
      expect(find.byType(EditorPickDetailScreen), findsOneWidget);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
