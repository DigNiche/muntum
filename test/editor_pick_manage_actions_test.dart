import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/components/cards/map_horizontal_card.dart';
import 'package:muntum/components/popup_widget.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/screens/home/editor_pick_detail_screen.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_manage_card.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_edit_screen.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_manage_screen.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'support/editor_pick_fixture.dart';

void main() {
  setUp(
    () => AuthState.instance.replace(
      accessToken: 'fixture',
      userId: 'manager',
      role: 'MANAGER',
    ),
  );
  tearDown(AuthState.instance.clear);
  Future<void> show(
    WidgetTester tester,
    Widget child, {
    double width = 390,
    TargetPlatform platform = TargetPlatform.iOS,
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
          theme: AppTheme.light.copyWith(platform: platform),
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder popupPanel() => find.descendant(
    of: find.byType(Dialog),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.padding == EdgeInsets.fromLTRB(16.w, 24.h, 16.w, 16.h),
    ),
  );
  Finder button(String text) => find.byWidgetPredicate(
    (widget) => widget is ButtonSolid && widget.text == text,
  );

  for (final width in [320.0, 390.0, 430.0]) {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets(
        'delete popup matches announcement dimensions at $width / $platform',
        (tester) async {
          final api = EditorPickFixtureApi();
          await show(
            tester,
            EditorPickManageScreen(service: EditorPickService(client: api)),
            width: width,
            platform: platform,
          );
          await tester.tap(find.byTooltip('에디터픽 더보기').first);
          await tester.pumpAndSettle();
          await tester.tap(find.text('삭제하기'));
          await tester.pumpAndSettle();
          expect(find.text('삭제된 데이터는 복구할 수 없어요.'), findsOneWidget);
          final editorPanel = tester.getRect(popupPanel());
          final cancelSize = tester.getSize(button('취소'));
          final deleteSize = tester.getSize(button('삭제'));
          expect(
            tester.widget<ButtonSolid>(button('삭제')).boxColor,
            AppColors.error,
          );
          await tester.tap(find.text('취소'));
          await tester.pumpAndSettle();
          expect(api.deletedIds, isEmpty);
          await show(
            tester,
            Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showPopupWidget(
                    context: context,
                    title: '공지사항을 삭제할까요?',
                    description: '삭제된 데이터는 복구할 수 없어요.',
                    text1: '취소',
                    text2: '삭제',
                    text2Color: AppColors.error,
                    onText1Tap: () => Navigator.pop(context),
                    onText2Tap: () => Navigator.pop(context),
                  ),
                  child: const Text('공지사항 팝업'),
                ),
              ),
            ),
            width: width,
            platform: platform,
          );
          await tester.tap(find.text('공지사항 팝업'));
          await tester.pumpAndSettle();
          expect(tester.getRect(popupPanel()), editorPanel);
          expect(tester.getSize(button('취소')), cancelSize);
          expect(tester.getSize(button('삭제')), deleteSize);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final target in ['title', 'image', 'padding']) {
    testWidgets('tapping tile $target opens public detail, not editor', (
      tester,
    ) async {
      final api = EditorPickFixtureApi();
      await show(
        tester,
        EditorPickManageScreen(service: EditorPickService(client: api)),
      );
      if (target == 'title') {
        await tester.tap(find.text(api.items.first['title'] as String));
      } else if (target == 'image') {
        await tester.tap(
          find.byKey(const ValueKey('editor-pick-manage-thumbnail')).first,
        );
      } else {
        await tester.tapAt(
          tester.getTopLeft(find.byType(EditorPickManageCard).first) +
              const Offset(4, 4),
        );
      }
      await tester.pumpAndSettle();
      expect(find.byType(EditorPickDetailScreen), findsOneWidget);
      expect(find.byType(EditorPickEditScreen), findsNothing);
      expect(find.byType(MapHorizontalCard), findsNWidgets(3));
      expect(
        api.calls.where(
          (call) =>
              call.path ==
              ApiEndpoints.editorPick(api.items.first['id'] as String),
        ),
        hasLength(1),
      );
      expect(
        api.calls.where(
          (call) =>
              call.path ==
              ApiEndpoints.managerEditorPick(api.items.first['id'] as String),
        ),
        isEmpty,
      );
      expect(api.writes, isEmpty);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(EditorPickManageScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
