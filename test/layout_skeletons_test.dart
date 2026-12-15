import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/utils/user_card_layout.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('SUIT');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/SUIT-$weight.ttf'));
    }
    await font.load();
  });

  for (final viewport in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(1024, 768),
  ]) {
    testWidgets('screen-specific loading layouts fit $viewport', (
      tester,
    ) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final layouts = <Widget>[
        for (final type in SkeletonListType.values)
          ListLayoutSkeleton(type: type, showCount: true),
        const SkeletonPage(child: BookmarkGridSkeleton()),
        const SkeletonPage(child: VisitRecordSkeleton()),
        const KeywordChipsSkeleton(),
        const KeywordChipsSkeleton(centered: true),
        const DocumentSkeleton(),
        const TermsSettingsSkeleton(),
        const ApplicationDetailSkeleton(),
        const CurationReviewSkeleton(),
        const ReportHistorySkeleton(),
        const TasteCarouselSkeleton(),
        const MapLayoutSkeleton(),
        const ProgramCarouselSkeleton(),
        const SkeletonPage(child: HotProgramsSkeleton()),
      ];
      for (final layout in layouts) {
        await tester.pumpWidget(
          ScreenUtilPlusInit(
            designSize: const Size(390, 844),
            builder: (_, _) => MaterialApp(
              home: Scaffold(body: SizedBox(height: 180, child: layout)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byType(SkeletonBlock),
          findsWidgets,
          reason: '${layout.runtimeType}',
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull, reason: '${layout.runtimeType}');
      }
    });
  }

  testWidgets(
    'bookmark skeleton reserves a two-column poster grid with live dimensions',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ScreenUtilPlusInit(
          designSize: const Size(390, 844),
          builder: (_, _) => const MaterialApp(
            home: Scaffold(
              body: SkeletonPage(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: BookmarkGridSkeleton(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final first = tester.getRect(
        find.byKey(const ValueKey('bookmark-skeleton-poster-0')),
      );
      final second = tester.getRect(
        find.byKey(const ValueKey('bookmark-skeleton-poster-1')),
      );
      final third = tester.getRect(
        find.byKey(const ValueKey('bookmark-skeleton-poster-2')),
      );
      expect(first.size, const Size(168, 213));
      expect(first.top, second.top);
      expect(second.left - first.right, 12);
      expect(third.top, greaterThan(first.bottom + 32));
    },
  );

  testWidgets(
    'member placeholders share the responsive height used by live user cards',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      late double expected;
      await tester.pumpWidget(
        ScreenUtilPlusInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  expected = UserCardLayout.height(context);
                  return const ListLayoutSkeleton(
                    type: SkeletonListType.member,
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final first = find.byType(ListItemLayoutSkeleton).first;
      expect(tester.getSize(first).height, closeTo(expected, .01));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('representative loading pages render at full phone size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final pages = <String, Widget>{
      'scraps': const SkeletonPage(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: BookmarkGridSkeleton(),
      ),
      'records': const SkeletonPage(
        child: Column(children: [VisitRecordSkeleton(), VisitRecordSkeleton()]),
      ),
      'management': const ListLayoutSkeleton(
        type: SkeletonListType.managerProgram,
        showCount: true,
      ),
      'review': const ListLayoutSkeleton(type: SkeletonListType.review),
      'document': const DocumentSkeleton(),
      'map': const MapLayoutSkeleton(),
      'explore': const SkeletonPage(
        padding: EdgeInsets.zero,
        child: HotProgramsSkeleton(),
      ),
    };
    for (final page in pages.entries) {
      await tester.pumpWidget(
        ScreenUtilPlusInit(
          designSize: const Size(390, 844),
          builder: (_, _) => RepaintBoundary(
            key: const ValueKey('loading-page-preview'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              home: Scaffold(body: page.value),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: page.key);
      if (Platform.environment['MUNTUM_SKELETON_CAPTURE'] == '1') {
        await tester.runAsync(() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('loading-page-preview')),
          );
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            '/tmp/muntum-loading-${page.key}.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    }
  });
}
