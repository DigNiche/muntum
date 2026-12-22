import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/home/components/vibe_mate_section.dart';
import 'package:muntum/screens/home/components/two_row_horizontal_card_carousel.dart';
import 'package:muntum/screens/mypage/audience/keyword_change_screen.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/stores/user_preference_store.dart';
import '../test/support/vibe_mate_read_fixture.dart';
import '../test/support/vibe_mate_keyword_edit_fixture.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Future<void> capture(WidgetTester tester, String name) async {
    await tester.pumpAndSettle();
    // SVG decoding and the native compositor can complete after Flutter settles.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot(name);
  }

  tearDown(() {
    AuthState.instance.clear();
    UserPreferenceStore.instance.clear();
  });

  testWidgets(
    'native low-result prompt opens shared keyword editor and refreshes after save',
    (tester) async {
      AuthState.instance.replace(
        accessToken: 'vibe-ui-fixture',
        userId: 'vibe-ui-fixture',
      );
      final api = VibeMateReadFixture()..programCount = 0;
      final taste = VibeEditTasteService();
      UserPreferenceStore.instance.updateKeywords(
        taste.selected.map((k) => k.name),
      );
      final sectionKey = GlobalKey<VibeMateSectionState>();
      await tester.pumpWidget(
        ScreenUtilPlusInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: Scaffold(
              appBar: AppBar(title: const Text('탐색')),
              body: ListView(
                children: [
                  VibeMateSection(
                    key: sectionKey,
                    service: ProgramService(client: api),
                    isActive: true,
                    keywordEditorBuilder: (_) => KeywordChangeScreen(
                      initiallyEditing: true,
                      popAfterSave: true,
                      keywordService: VibeEditKeywordService(),
                      tasteService: taste,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('아직 취향이 비슷한 사용자를 찾지 못했어요'), findsOneWidget);
      await capture(tester, '01-vibe-zero-keyword-prompt');
      await tester.tap(find.text('취향 키워드 추가하기'));
      await tester.pumpAndSettle();
      expect(find.text('키워드 편집'), findsOneWidget);
      await capture(tester, '02-vibe-shared-keyword-editor');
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
      expect(find.byType(KeywordChangeScreen), findsNothing);
      expect(find.byType(TwoRowHorizontalCardCarousel), findsOneWidget);
      expect(taste.saves, hasLength(1));
      expect(api.recommendationReads, 2);
      await capture(tester, '03-vibe-two-programs-fixture');
      api.programCount = 1;
      (await sectionKey.currentState!.prepareRefresh())();
      await tester.pumpAndSettle();
      expect(find.byType(TwoRowHorizontalCardCarousel), findsNothing);
      expect(find.text('추천 프로그램 1'), findsOneWidget);
      expect(find.textContaining('더 많은 추천'), findsOneWidget);
      await capture(tester, '04-vibe-one-keyword-prompt');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pumpAndSettle();
    },
  );
}
