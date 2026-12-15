import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/models/vibe_mate_recommendations.dart';
import 'package:muntum/screens/home/components/explore_taste_section.dart';
import 'package:muntum/screens/home/components/guest_taste_teaser.dart';
import 'package:muntum/screens/home/explore_screen.dart';
import 'package:muntum/screens/onboarding/initial_screen.dart';
import 'package:muntum/services/guest_taste_service.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/stores/auth_state.dart';

class _Programs extends ProgramService {
  @override
  Future<VibeMateRecommendations> fetchVibeMateRecommendations({
    int page = 0,
    int size = 8,
  }) async => VibeMateRecommendations(programs: empty);

  Completer<void>? ready;
  final empty = PageResponse<ProgramModel>.fromList([]);
  @override
  Future<PageResponse<ProgramModel>> fetchBannerPrograms() async {
    await ready?.future;
    return PageResponse.fromList([
      ProgramModel.fromJson({'title': '신규 프로그램'}),
    ]);
  }

  @override
  Future<PageResponse<ProgramModel>> fetchHotKeywordPrograms({
    ProgramType? programType,
    Filter? chip,
    bool? includeEnded,
    int topN = 5,
    int page = 0,
    int size = 20,
  }) async {
    await ready?.future;
    return empty;
  }

  @override
  Future<PageResponse<ProgramModel>> fetchHotPrograms({
    int page = 0,
    int size = 20,
  }) async {
    await ready?.future;
    return empty;
  }

  @override
  Future<PageResponse<ProgramModel>> fetchClosingSoon({
    Filter? chip,
    int page = 0,
    int size = 20,
  }) async {
    await ready?.future;
    return empty;
  }
}

class _Guest extends GuestTasteService {
  int loads = 0;
  @override
  Future<List<GuestTasteRecommendation>> load() async {
    loads++;
    return [];
  }
}

void main() {
  setUpAll(() async {
    final font = FontLoader('SUIT');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/SUIT-$weight.ttf'));
    }
    await font.load();
  });
  setUp(AuthState.instance.clear);
  tearDown(AuthState.instance.clear);

  Future<void> show(
    WidgetTester tester,
    _Programs programs,
    _Guest guest,
    ValueNotifier<bool> active,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => RepaintBoundary(
          key: const ValueKey('explore-spacing-preview'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: Scaffold(
              body: ValueListenableBuilder<bool>(
                valueListenable: active,
                builder: (_, selected, _) => ExploreScreen(
                  isActive: selected,
                  programService: programs,
                  guestTasteService: guest,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('guest first section matches the supplied Figma title spacing', (
    tester,
  ) async {
    final active = ValueNotifier(true);
    addTearDown(active.dispose);
    await show(tester, _Programs(), _Guest(), active);
    final pageTitle = tester.getRect(find.text('탐색'));
    final sectionTitle = tester.getRect(find.text('유형별 모아보기'));
    expect(sectionTitle.top - pageTitle.bottom, closeTo(30.5, .01));
    if (Platform.environment['MUNTUM_UI_CAPTURE'] != '1') return;
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('explore-spacing-preview')),
      );
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '/tmp/muntum-explore-spacing.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  });

  testWidgets(
    'guest starts with types, then teaser, hot, newly introduced; keeps existing closing CTA',
    (tester) async {
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      final guest = _Guest();
      await show(tester, _Programs(), guest, active);
      expect(find.byType(ExploreTasteSection), findsNothing);
      expect(find.text('내 취향 모아보기'), findsNothing);
      expect(find.byType(GuestTasteTeaser), findsOneWidget);
      final types = tester.getTopLeft(find.text('유형별 모아보기')).dy;
      final teaser = tester.getTopLeft(find.byType(GuestTasteTeaser)).dy;
      final hot = tester.getTopLeft(find.text('🔥인기 있는')).dy;
      final introduced = tester.getTopLeft(find.text('✨새롭게 소개된')).dy;
      expect(types, lessThan(150));
      expect(teaser, greaterThan(types));
      expect(hot, greaterThan(teaser));
      expect(introduced, greaterThan(hot));
      expect(find.text('전체보기'), findsNWidgets(2));
      expect(find.text('⏰ 이번달에 끝나는'), findsOneWidget);
      expect(guest.loads, 1);
      active.value = false;
      await tester.pump();
      active.value = true;
      await tester.pump();
      expect(guest.loads, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'guest teaser also occupies its position while other sections load',
    (tester) async {
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      final programs = _Programs()..ready = Completer<void>();
      await show(tester, programs, _Guest(), active);
      expect(find.byType(GuestTasteTeaser), findsOneWidget);
      for (final text in [
        '유형별 모아보기',
        '전체',
        '전시',
        '공연',
        '체험',
        '축제',
        '🔥인기 있는',
        '✨새롭게 소개된',
        '⏰ 이번달에 끝나는',
        '로그인하고 추천 받기',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      expect(find.text('전체보기'), findsNWidgets(2));
      expect(find.byType(ProgramCarouselSkeleton), findsNWidgets(3));
      expect(find.byType(HotProgramsSkeleton), findsOneWidget);
      final before = tester.getTopLeft(find.byType(GuestTasteTeaser)).dy;
      programs.ready!.complete();
      await tester.pump();
      expect(find.byType(GuestTasteTeaser), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(GuestTasteTeaser)).dy,
        greaterThan(100),
      );
      expect(before, greaterThan(100));
    },
  );

  testWidgets(
    'returning from the actual login back button refreshes without a Future-returning setState',
    (tester) async {
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      final guest = _Guest();
      await show(tester, _Programs(), guest, active);

      for (var visit = 0; visit < 2; visit++) {
        final loginButton = find.text('로그인하고 추천 받기');
        await tester.ensureVisible(loginButton);
        await tester.pumpAndSettle();
        await tester.tap(loginButton);
        await tester.pumpAndSettle();
        expect(find.byType(InitialScreen), findsOneWidget);

        final backButton = find
            .descendant(
              of: find.byType(InitialScreen),
              matching: find.byType(GestureDetector),
            )
            .first;
        await tester.tap(backButton);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(InitialScreen), findsNothing);
        expect(find.byType(GuestTasteTeaser), findsOneWidget);
        expect(guest.loads, visit + 2);
      }
    },
  );

  testWidgets(
    'logged-in layout retains personal taste and omits the guest teaser',
    (tester) async {
      AuthState.instance.replace(accessToken: 'test');
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      final guest = _Guest();
      await show(tester, _Programs(), guest, active);
      expect(find.byType(GuestTasteTeaser), findsNothing);
      expect(find.byType(ExploreTasteSection), findsOneWidget);
      expect(find.text('내 취향 모아보기'), findsOneWidget);
      expect(guest.loads, 0);
    },
  );
}
