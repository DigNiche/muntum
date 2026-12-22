import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/screens/home/components/vibe_mate_keyword_prompt.dart';
import 'package:muntum/screens/mypage/audience/keyword_change_screen.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/home/components/vibe_mate_section.dart';
import 'package:muntum/screens/home/components/two_row_horizontal_card_carousel.dart';
import 'package:muntum/screens/home/explore_screen.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/services/taste_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/stores/user_preference_store.dart';

import 'support/vibe_mate_read_fixture.dart';
import 'support/vibe_mate_keyword_edit_fixture.dart';

void main() {
  setUp(
    () => AuthState.instance.replace(accessToken: 'fixture', userId: 'viewer'),
  );
  tearDown(() {
    AuthState.instance.clear();
    UserPreferenceStore.instance.clear();
  });

  Future<void> show(
    WidgetTester tester,
    Widget page, {
    double width = 390,
  }) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: page),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Widget section(
    VibeMateReadFixture api, {
    GlobalKey<VibeMateSectionState>? key,
  }) => SingleChildScrollView(
    child: VibeMateSection(
      key: key,
      service: ProgramService(client: api),
      isActive: true,
    ),
  );

  testWidgets('guest has no section, loading UI, or API request', (
    tester,
  ) async {
    AuthState.instance.clear();
    final api = VibeMateReadFixture();
    await show(tester, section(api));
    expect(api.recommendationReads, 0);
    expect(find.textContaining('취향이 비슷한'), findsNothing);
    expect(find.byType(HotProgramsSkeleton), findsNothing);
  });

  for (final width in [320.0, 390.0, 430.0]) {
    testWidgets('reuses two-row carousel in server order at width $width', (
      tester,
    ) async {
      final api = VibeMateReadFixture();
      await show(tester, section(api), width: width);
      await tester.pumpAndSettle();
      final carousel = tester.widget<TwoRowHorizontalCardCarousel>(
        find.byType(TwoRowHorizontalCardCarousel),
      );
      expect(carousel.programs.map((program) => program.title), [
        '추천 프로그램 1',
        '추천 프로그램 2',
        '추천 프로그램 3',
        '추천 프로그램 4',
      ]);
      expect(carousel.entrySource, 'explore_vibe_mate');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('one keyword keeps every recommendation and opens the editor', (
    tester,
  ) async {
    UserPreferenceStore.instance.updateKeywords(['사진맛집']);
    final api = VibeMateReadFixture()..programCount = 2;
    await show(
      tester,
      SingleChildScrollView(
        child: VibeMateSection(
          service: ProgramService(client: api),
          isActive: true,
          keywordEditorBuilder: (_) => const Scaffold(body: Text('키워드 편집')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.text('추천 프로그램 1'), const Offset(-390, 0));
    await tester.pumpAndSettle();
    expect(find.text('추천 프로그램 2').hitTestable(), findsOneWidget);
    await tester.tap(find.textContaining('더 많은 추천'));
    await tester.pumpAndSettle();
    expect(find.text('키워드 편집'), findsOneWidget);
  });

  for (final count in [0, 1, 2]) {
    for (final width in [320.0, 390.0, 430.0]) {
      testWidgets(
        '$count recommendations use the requested threshold at width $width',
        (tester) async {
          final api = VibeMateReadFixture()..programCount = count;
          await show(tester, section(api), width: width);
          await tester.pumpAndSettle();
          expect(
            find.byType(VibeMateKeywordPrompt),
            count == 0 ? findsOneWidget : findsNothing,
          );
          expect(
            find.byType(TwoRowHorizontalCardCarousel),
            count < 2 ? findsNothing : findsOneWidget,
          );
          expect(
            find.byType(VibeMateKeywordBanner),
            count == 1 ? findsOneWidget : findsNothing,
          );
          if (count == 1) {
            expect(find.text('추천 프로그램 1'), findsOneWidget);
            expect(find.textContaining('더 많은 추천'), findsOneWidget);
          }
          if (count == 0) {
            expect(find.text('아직 취향이 비슷한 사용자를 찾지 못했어요'), findsOneWidget);
            expect(find.text('취향 키워드 추가하기'), findsOneWidget);
            expect(
              tester
                  .getSize(
                    find.byKey(const ValueKey('vibe-mate-keyword-prompt')),
                  )
                  .width,
              closeTo(width * 350 / 390, .1),
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'keyword CTA opens the shared editor, saving returns and refreshes recommendations once',
    (tester) async {
      final api = VibeMateReadFixture()..programCount = 0;
      final taste = VibeEditTasteService();
      UserPreferenceStore.instance.updateKeywords(
        taste.selected.map((k) => k.name),
      );
      await show(
        tester,
        SingleChildScrollView(
          child: VibeMateSection(
            service: ProgramService(client: api),
            isActive: true,
            keywordEditorBuilder: (_) => KeywordChangeScreen(
              initiallyEditing: true,
              popAfterSave: true,
              keywordService: VibeEditKeywordService(),
              tasteService: taste,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('취향 키워드 추가하기'));
      await tester.pumpAndSettle();
      final editor = tester.widget<KeywordChangeScreen>(
        find.byType(KeywordChangeScreen),
      );
      expect(editor.initiallyEditing, isTrue);
      expect(editor.popAfterSave, isTrue);
      expect(find.text('키워드 편집'), findsOneWidget);
      expect(api.recommendationReads, 1);
      final row = find
          .ancestor(of: find.text('사진맛집'), matching: find.byType(Row))
          .first;
      await tester.tap(
        find.descendant(of: row, matching: find.byType(GestureDetector)).first,
      );
      await tester.pump();
      api.programCount = 2;
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(taste.saves, hasLength(1));
      expect(taste.saves.single, contains('사진맛집'));
      expect(find.byType(KeywordChangeScreen), findsNothing);
      expect(find.byType(TwoRowHorizontalCardCarousel), findsOneWidget);
      expect(api.recommendationReads, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'initial API error is not presented as a successful empty recommendation',
    (tester) async {
      final api = VibeMateReadFixture()
        ..error = const ApiException(statusCode: 500, message: '실패');
      await show(tester, section(api));
      await tester.pumpAndSettle();
      expect(find.byType(VibeMateKeywordPrompt), findsNothing);
      expect(find.text('추천을 불러오지 못했어요. 다시 시도'), findsOneWidget);
    },
  );

  testWidgets('initial skeleton affects cards only; heading remains text', (
    tester,
  ) async {
    final api = VibeMateReadFixture()..pendingVibe = Completer<void>();
    await show(tester, section(api));
    expect(find.text('💘 취향이 비슷한 사용자의 스크랩'), findsOneWidget);
    expect(find.byType(HotProgramsSkeleton), findsOneWidget);
    api.pendingVibe!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(HotProgramsSkeleton), findsNothing);
  });

  for (final reason in [
    'NOT_ENOUGH_TASTE_KEYWORDS',
    'NOT_ENOUGH_VIBEMATE',
    'NO_CANDIDATES',
    'FUTURE_REASON',
  ]) {
    testWidgets('renders explicit $reason advisory without promising results', (
      tester,
    ) async {
      final api = VibeMateReadFixture()..emptyReason = reason;
      await show(tester, section(api));
      await tester.pumpAndSettle();
      expect(find.textContaining('아직 취향이 비슷한 사용자를 찾지 못했어요'), findsOneWidget);
      expect(find.byType(TwoRowHorizontalCardCarousel), findsNothing);
      expect(find.textContaining('추천이 나와요'), findsNothing);
    });
  }

  testWidgets('empty page without reason shows the requested keyword prompt', (
    tester,
  ) async {
    await show(
      tester,
      section(VibeMateReadFixture()..emptyWithoutReason = true),
    );
    await tester.pumpAndSettle();
    expect(find.text('취향 키워드 추가하기'), findsOneWidget);
    expect(find.byType(TwoRowHorizontalCardCarousel), findsNothing);
  });

  testWidgets('refresh retains old cards until explicitly published', (
    tester,
  ) async {
    final api = VibeMateReadFixture();
    final key = GlobalKey<VibeMateSectionState>();
    await show(tester, section(api, key: key));
    api
      ..label = '새 추천'
      ..pendingVibe = Completer<void>();
    final request = key.currentState!.prepareRefresh();
    await tester.pump();
    expect(find.text('추천 프로그램 1'), findsOneWidget);
    expect(find.byType(HotProgramsSkeleton), findsNothing);
    api.pendingVibe!.complete();
    final publish = await request;
    await tester.pump();
    expect(find.text('추천 프로그램 1'), findsOneWidget);
    publish();
    await tester.pumpAndSettle();
    expect(find.text('새 추천 1'), findsOneWidget);
  });

  testWidgets('failed refresh retains rows and allows retry', (tester) async {
    final api = VibeMateReadFixture();
    final key = GlobalKey<VibeMateSectionState>();
    await show(tester, section(api, key: key));
    api.error = const ApiException(statusCode: 500, message: '오류');
    await expectLater(
      key.currentState!.prepareRefresh(),
      throwsA(isA<ApiException>()),
    );
    await tester.pump();
    expect(find.text('추천 프로그램 1'), findsOneWidget);
    api
      ..error = null
      ..label = '재시도 추천';
    (await key.currentState!.prepareRefresh())();
    await tester.pumpAndSettle();
    expect(find.text('재시도 추천 1'), findsOneWidget);
  });

  testWidgets('logout and account switch discard previous pending results', (
    tester,
  ) async {
    final api = VibeMateReadFixture()..pendingVibe = Completer<void>();
    final oldRequest = api.pendingVibe!;
    await show(tester, section(api));
    AuthState.instance.clear();
    await tester.pump();
    expect(find.textContaining('취향이 비슷한'), findsNothing);
    api
      ..pendingVibe = null
      ..label = '다른 계정';
    AuthState.instance.replace(accessToken: 'other', userId: 'other-viewer');
    await tester.pumpAndSettle();
    oldRequest.complete();
    await tester.pumpAndSettle();
    expect(find.text('추천 프로그램 1'), findsNothing);
    expect(find.text('다른 계정 1'), findsOneWidget);
    api.label = '세 번째 계정';
    AuthState.instance.replace(accessToken: 'third', userId: 'third-viewer');
    await tester.pumpAndSettle();
    expect(find.text('다른 계정 1'), findsNothing);
    expect(find.text('세 번째 계정 1'), findsOneWidget);
  });

  testWidgets(
    'taste changes re-read recommendations without losing existing cards',
    (tester) async {
      final api = VibeMateReadFixture();
      await show(tester, section(api));
      api
        ..pendingVibe = Completer<void>()
        ..label = '변경된 취향';
      UserPreferenceStore.instance.updateKeywords(['새 키워드']);
      await tester.pump();
      expect(api.recommendationReads, 2);
      expect(find.text('추천 프로그램 1'), findsOneWidget);
      api.pendingVibe!.complete();
      await tester.pumpAndSettle();
      expect(find.text('변경된 취향 1'), findsOneWidget);
    },
  );

  testWidgets(
    'Explore inserts section between new and closing and refreshes atomically',
    (tester) async {
      final api = VibeMateReadFixture();
      await show(
        tester,
        ExploreScreen(
          isActive: true,
          programService: ProgramService(client: api),
          guestTasteService: VibeMateGuestFixture(),
          tasteService: TasteService(client: api),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('✨새롭게 소개된')).dy,
        lessThan(tester.getTopLeft(find.byType(VibeMateSection)).dy),
      );
      expect(
        tester.getTopLeft(find.byType(VibeMateSection)).dy,
        lessThan(tester.getTopLeft(find.text('⏰ 이번달에 끝나는')).dy),
      );
      api
        ..label = '새 추천'
        ..pendingPublic = Completer<void>();
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
      await tester.pump();
      expect(find.text('추천 프로그램 1'), findsOneWidget);
      expect(find.text('새 추천 1'), findsNothing);
      api.pendingPublic!.complete();
      await refresh;
      await tester.pumpAndSettle();
      expect(find.text('새 추천 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
      AuthState.instance.clear();
      await tester.pump();
      expect(find.byType(VibeMateSection), findsNothing);
    },
  );
}
