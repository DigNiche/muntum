import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_edit_screen.dart';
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
  Future<void> open(WidgetTester tester, EditorPickFixtureApi api) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => EditorPickEditScreen(
                      editorPickId: api.items.first['id'] as String,
                      editorService: EditorPickService(client: api),
                    ),
                  ),
                ),
                child: const Text('수정 화면 열기'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('수정 화면 열기'));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    tester.widget<AppBarWidget>(find.byType(AppBarWidget)).onLeadingTap!();
    await tester.pumpAndSettle();
  }

  testWidgets('unchanged edit closes without confirmation', (tester) async {
    final api = EditorPickFixtureApi();
    await open(tester, api);
    await back(tester);
    expect(find.byType(EditorPickEditScreen), findsNothing);
    expect(find.byType(Dialog), findsNothing);
    expect(api.writes, isEmpty);
  });

  for (final field in [0, 1]) {
    testWidgets(
      'changed text field $field confirms, cancel retains and leave discards',
      (tester) async {
        final api = EditorPickFixtureApi();
        await open(tester, api);
        await tester.enterText(find.byType(TextField).at(field), '저장하지 않은 변경');
        await back(tester);
        expect(find.text('페이지를 나갈까요?'), findsOneWidget);
        expect(find.text('수정 중인 내용이 저장되지 않습니다.'), findsOneWidget);
        await tester.tap(find.text('취소'));
        await tester.pumpAndSettle();
        expect(find.byType(EditorPickEditScreen), findsOneWidget);
        expect(
          tester
              .widget<TextField>(find.byType(TextField).at(field))
              .controller!
              .text,
          '저장하지 않은 변경',
        );
        await back(tester);
        await tester.tap(find.text('나가기'));
        await tester.pumpAndSettle();
        expect(find.byType(EditorPickEditScreen), findsNothing);
        expect(api.writes, isEmpty);
      },
    );
  }

  testWidgets(
    'system back confirms changed programs and does not open duplicate dialogs',
    (tester) async {
      final api = EditorPickFixtureApi();
      await open(tester, api);
      await tester.ensureVisible(find.byTooltip('프로그램 삭제: 프로그램 3'));
      await tester.tap(find.byTooltip('프로그램 삭제: 프로그램 3'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      tester.widget<AppBarWidget>(find.byType(AppBarWidget)).onLeadingTap!();
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(find.text('프로그램 정보 (2/5)'), findsOneWidget);
      expect(api.writes, isEmpty);
    },
  );

  testWidgets('reverting text to its saved value allows immediate exit', (
    tester,
  ) async {
    final api = EditorPickFixtureApi();
    await open(tester, api);
    await tester.enterText(find.byType(TextField).first, '변경');
    await tester.enterText(
      find.byType(TextField).first,
      api.items.first['title'] as String,
    );
    await back(tester);
    expect(find.byType(EditorPickEditScreen), findsNothing);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets(
    'adding a program is dirty; removing it restores the saved selection',
    (tester) async {
      final api = EditorPickFixtureApi();
      await open(tester, api);
      await tester.ensureVisible(find.text('프로그램 추가'));
      await tester.tap(find.text('프로그램 추가'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('프로그램 4'));
      await tester.pumpAndSettle();
      await back(tester);
      expect(find.byType(Dialog), findsOneWidget);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('프로그램 삭제: 프로그램 4'));
      await tester.tap(find.byTooltip('프로그램 삭제: 프로그램 4'));
      await tester.pumpAndSettle();
      await back(tester);
      expect(find.byType(EditorPickEditScreen), findsNothing);
      expect(api.writes, isEmpty);
    },
  );

  testWidgets('removing the saved cover requires discard confirmation', (
    tester,
  ) async {
    final api = EditorPickFixtureApi()
      ..imageUrl = 'https://example.invalid/cover.jpg';
    await open(tester, api);
    await tester.tap(find.byKey(const ValueKey('photo-remove-button')));
    await tester.pumpAndSettle();
    await back(tester);
    expect(find.byType(Dialog), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('editor-pick-add-image')), findsOneWidget);
    expect(api.writes, isEmpty);
  });

  testWidgets('successful save exits without confirmation', (tester) async {
    final api = EditorPickFixtureApi()
      ..imageUrl = 'https://example.invalid/cover.jpg';
    await open(tester, api);
    await tester.enterText(find.byType(TextField).first, '저장한 제목');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.ensureVisible(find.text('저장하기'));
    await tester.tap(find.text('저장하기'));
    await tester.pumpAndSettle();
    expect(api.writes, hasLength(1));
    expect(find.byType(EditorPickEditScreen), findsNothing);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets(
    'failed save stays dirty and pending save blocks back navigation',
    (tester) async {
      final api = EditorPickFixtureApi()
        ..imageUrl = 'https://example.invalid/cover.jpg';
      await open(tester, api);
      await tester.enterText(find.byType(TextField).first, '변경');
      FocusManager.instance.primaryFocus?.unfocus();
      api.saveFailure = const ApiException(message: '저장 실패');
      await tester.ensureVisible(find.text('저장하기'));
      await tester.tap(find.text('저장하기'));
      await tester.pumpAndSettle();
      await back(tester);
      expect(find.byType(Dialog), findsOneWidget);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      api.saveFailure = null;
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      api.pendingSave = Completer<void>();
      await tester.ensureVisible(find.text('저장하기'));
      await tester.tap(find.text('저장하기'));
      await tester.pump();
      expect(api.writes, hasLength(2));
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(EditorPickEditScreen), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      api.pendingSave!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(EditorPickEditScreen), findsNothing);
    },
  );
}
