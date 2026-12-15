import 'dart:async';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_manage_card.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_manage_screen.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/stores/auth_state.dart';
import '../test/support/editor_pick_fixture.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  tearDown(AuthState.instance.clear);

  Future<void> show(WidgetTester tester, EditorPickFixtureApi api) async {
    await tester.pumpWidget(const SizedBox.shrink());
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
          home: EditorPickManageScreen(service: EditorPickService(client: api)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Allow the Scaffold's FAB entrance to reach its visible scale before capture.
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (tester.getRect(find.byType(FloatingActionButton)).width < 40.w) {
      if (DateTime.now().isAfter(deadline)) {
        fail('The static create button is not visible.');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  testWidgets(
    'native manager empty message is centered and skeleton matches data layout',
    (tester) async {
      final empty = EditorPickFixtureApi(count: 0);
      await show(tester, empty);
      final viewport = tester.getRect(
        find.byKey(const ValueKey('editor-pick-manage-state')),
      );
      final message = tester.getRect(find.text('등록된 에디터픽이 없어요.'));
      expect(message.center.dx, closeTo(viewport.center.dx, .1));
      expect(message.center.dy, closeTo(viewport.center.dy, .1));
      await binding.takeScreenshot('01-manager-empty-centered');

      final api = EditorPickFixtureApi(count: 4)..pending = Completer<void>();
      for (var index = 0; index < api.items.length; index++) {
        api.items[index]['title'] = '에디터픽 ${index + 1}\n프로그램을 소개합니다';
      }
      await show(tester, api);
      final skeleton = tester.getRect(find.byType(EditorPickManageCard).first);
      final thumbnail = tester.getRect(
        find.byKey(const ValueKey('editor-pick-manage-thumbnail')).first,
      );
      await binding.takeScreenshot('02-manager-loading-matched');
      api.pending!.complete();
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(EditorPickManageCard).first), skeleton);
      expect(
        tester.getRect(
          find.byKey(const ValueKey('editor-pick-manage-thumbnail')).first,
        ),
        thumbnail,
      );
      expect(find.text('4개'), findsOneWidget);
      await binding.takeScreenshot('03-manager-data-fixture');
      expect(api.writes, isEmpty);
      expect(api.deletedIds, isEmpty);
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pumpAndSettle();
    },
  );
}
