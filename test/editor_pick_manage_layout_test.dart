import 'dart:async';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/app_refresh_indicator.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_manage_card.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_manage_screen.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'support/editor_pick_fixture.dart';

void main() {
  setUp(
    () => AuthState.instance.replace(
      accessToken: 'fixture',
      userId: 'fixture',
      role: 'MANAGER',
    ),
  );
  tearDown(AuthState.instance.clear);

  Future<void> show(
    WidgetTester tester,
    EditorPickFixtureApi api,
    Size size, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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
          home: EditorPickManageScreen(service: EditorPickService(client: api)),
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
    testWidgets(
      'empty message is centered horizontally and vertically at $size',
      (tester) async {
        final api = EditorPickFixtureApi(count: 0);
        await show(tester, api, size, textScale: 1.5);
        final area = tester.getRect(
          find.byKey(const ValueKey('editor-pick-manage-state')),
        );
        final message = tester.getRect(find.text('등록된 에디터픽이 없어요.'));
        expect(message.center.dx, closeTo(area.center.dx, .1));
        expect(message.center.dy, closeTo(area.center.dy, .1));
        expect(find.text('0개'), findsOneWidget);
        expect(find.byTooltip('에디터픽 추가'), findsOneWidget);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
        await tester.pumpAndSettle();
        expect(api.calls, hasLength(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('loading cards match populated card geometry at $size', (
      tester,
    ) async {
      final api = EditorPickFixtureApi(count: 1)..pending = Completer<void>();
      await show(tester, api, size);
      final loadingCard = tester.getRect(
        find.byType(EditorPickManageCard).first,
      );
      final image = tester.getRect(
        find.byKey(const ValueKey('editor-pick-manage-thumbnail')).first,
      );
      expect(find.byType(SkeletonBlock), findsWidgets);
      expect(find.text('0개'), findsNothing);
      api.pending!.complete();
      await tester.pumpAndSettle();
      final loadedCard = tester.getRect(
        find.byType(EditorPickManageCard).first,
      );
      final loadedImage = tester.getRect(
        find.byKey(const ValueKey('editor-pick-manage-thumbnail')).first,
      );
      expect(loadedCard, loadingCard);
      expect(loadedImage, image);
      expect(find.byType(SkeletonBlock), findsNothing);
      expect(find.text('1개'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'refresh keeps loaded cards without replacing them with skeletons',
    (tester) async {
      final api = EditorPickFixtureApi(count: 1);
      await show(tester, api, const Size(390, 844));
      api.pending = Completer<void>();
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
      expect(find.byType(EditorPickManageCard), findsOneWidget);
      expect(find.byType(SkeletonBlock), findsNothing);
      api.pending!.complete();
      await refresh;
      await tester.pumpAndSettle();
      expect(find.byType(AppRefreshIndicator), findsOneWidget);
    },
  );
}
