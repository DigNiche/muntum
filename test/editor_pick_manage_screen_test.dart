import 'dart:io';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_manage_card.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_edit_screen.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'support/editor_pick_fixture.dart';

void main() {
  setUp(
    () => AuthState.instance.replace(
      accessToken: 'fixture',
      role: 'MANAGER',
      userId: 'fixture',
    ),
  );
  tearDown(AuthState.instance.clear);
  setUpAll(() async {
    final font = FontLoader('SUIT')
      ..addFont(rootBundle.load('assets/fonts/SUIT-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/SUIT-Bold.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    TargetPlatform platform = TargetPlatform.iOS,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          theme: AppTheme.light.copyWith(platform: platform),
          home: RepaintBoundary(
            key: ValueKey('editor-pick-preview'),
            child: EditorPickManageScreen(
              service: EditorPickService(client: EditorPickFixtureApi()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final size in [
    const Size(320, 640),
    const Size(390, 844),
    const Size(834, 1194),
  ]) {
    testWidgets('editor pick preview fits $size and scrolls to its last card', (
      tester,
    ) async {
      await pumpScreen(tester, size: size);
      expect(find.text('에디터픽 관리'), findsOneWidget);
      expect(find.text('등록순'), findsOneWidget);
      expect(find.text('7개'), findsOneWidget);
      expect(find.text('복잡한건 다음에 볼게요\n편하게 보기 좋은 전시'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.byTooltip('에디터픽 추가'), findsOneWidget);
      expect(tester.takeException(), isNull);

      if (size.width == 390 &&
          Platform.environment['MUNTUM_EDITOR_PICK_CAPTURE'] == '1') {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('editor-pick-preview')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            '/tmp/muntum-editor-pick-preview.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1600));
      await tester.pumpAndSettle();
      expect(find.byType(EditorPickManageCard), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final action in ['수정하기', '삭제하기', '취소']) {
      testWidgets(
        '$platform menu previews $action without changing sample data',
        (tester) async {
          await pumpScreen(tester, platform: platform);
          await tester.tap(find.byTooltip('에디터픽 더보기').first);
          await tester.pumpAndSettle();
          expect(find.text('수정하기'), findsOneWidget);
          expect(find.text('삭제하기'), findsOneWidget);
          expect(find.text('취소'), findsOneWidget);
          expect(
            find.byType(CupertinoActionSheet),
            platform == TargetPlatform.iOS ? findsOneWidget : findsNothing,
          );
          expect(
            find.byType(BottomSheet),
            platform == TargetPlatform.android ? findsOneWidget : findsNothing,
          );
          await tester.tap(find.text(action));
          await tester.pumpAndSettle();
          if (action == '수정하기') {
            expect(find.byType(EditorPickEditScreen), findsOneWidget);
            expect(find.text('에디터픽 수정'), findsOneWidget);
          } else {
            if (action == '삭제하기') {
              expect(find.text('에디터픽을 삭제할까요?'), findsOneWidget);
              await tester.tap(find.text('취소'));
              await tester.pumpAndSettle();
            }
            expect(find.text('7개'), findsOneWidget);
          }
          expect(find.byType(CupertinoActionSheet), findsNothing);
          expect(find.byType(BottomSheet), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
