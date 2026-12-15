import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_program_tile.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_edit_screen.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/stores/auth_state.dart';
import '../test/support/editor_pick_fixture.dart';

class _LayoutApi extends EditorPickFixtureApi {
  static const titles = ['겸재 정선 – 조선의 눈으로 조선을 그리다', '한강페스티벌 – 겨울빛 서울크루즈'];

  @override
  Map<String, dynamic> program(int index, {String status = 'ACTIVE'}) => {
    ...super.program(index, status: status),
    if (index <= titles.length) 'title': titles[index - 1],
  };
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  tearDown(AuthState.instance.clear);

  Future<void> capture(WidgetTester tester, String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot(name);
  }

  testWidgets(
    'registration layout aligns remove icons and preserves selection',
    (tester) async {
      final api = _LayoutApi();
      AuthState.instance.replace(
        accessToken: 'layout-fixture',
        userId: 'layout-fixture',
        role: 'MANAGER',
      );
      await tester.pumpWidget(
        ScreenUtilPlusInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: EditorPickEditScreen(
              editorService: EditorPickService(client: api),
              programService: ProgramService(client: api),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await capture(tester, '01-registration-top-fixture');
      await tester.enterText(find.byType(TextField).first, '편하게 보기 좋은 전시');
      await tester.enterText(find.byType(TextField).last, '테스트용 설명입니다.');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      for (final title in _LayoutApi.titles) {
        await tester.ensureVisible(find.text('프로그램 추가'));
        await tester.tap(find.text('프로그램 추가'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(title));
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text('등록하기'));
      await tester.pumpAndSettle();
      expect(find.text('프로그램 정보 (2/5)'), findsOneWidget);
      for (final title in _LayoutApi.titles) {
        final tile = find.ancestor(
          of: find.text(title),
          matching: find.byType(EditorPickProgramTile),
        );
        final text = tester.widget<Text>(find.text(title));
        final firstLineHeight = text.style!.fontSize! * text.style!.height!;
        final icon = find.descendant(
          of: tile,
          matching: find.byIcon(Icons.close),
        );
        expect(
          tester.getCenter(icon).dy,
          closeTo(
            tester.getTopLeft(find.text(title)).dy + firstLineHeight / 2,
            .1,
          ),
        );
      }
      for (final icon in find.byIcon(Icons.close).evaluate()) {
        final tile = find.ancestor(
          of: find.byElementPredicate((element) => element == icon),
          matching: find.byType(EditorPickProgramTile),
        );
        expect(
          tester
              .getRect(find.byElementPredicate((element) => element == icon))
              .right,
          closeTo(tester.getRect(tile).right, .1),
        );
      }
      await capture(tester, '02-registration-programs-aligned-fixture');
      await tester.tap(find.byTooltip('프로그램 삭제: ${_LayoutApi.titles.first}'));
      await tester.pumpAndSettle();
      expect(find.text('프로그램 정보 (1/5)'), findsOneWidget);
      expect(find.text(_LayoutApi.titles.first), findsNothing);
      expect(find.text(_LayoutApi.titles.last), findsOneWidget);
      await capture(tester, '03-registration-after-remove-fixture');
      expect(api.writes, isEmpty);
      expect(api.deletedIds, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pumpAndSettle();
    },
  );
}
