import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/screens/mypage/common/profile_screen.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_manage_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStore.instance.clear();
  });
  tearDown(() => TokenStore.instance.clear());

  Future<void> pumpProfile(WidgetTester tester, {String? role}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (role != null) {
      await TokenStore.instance.saveTokens(
        accessToken: 'test-access-token',
        refreshToken: 'test-refresh-token',
        userId: 'test-user',
        nickname: '테스트',
        role: role,
      );
    }
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) =>
            const MaterialApp(home: Scaffold(body: ProfileScreen())),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('manager opens editor picks from profile and returns with back', (
    tester,
  ) async {
    await pumpProfile(tester, role: 'MANAGER');
    final tile = find.text('에디터픽 관리');
    expect(tile, findsOneWidget);
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.byType(EditorPickManageScreen), findsOneWidget);
    expect(find.text('에디터픽 관리'), findsWidgets);
    tester.widget<AppBarWidget>(find.byType(AppBarWidget)).onLeadingTap!();
    await tester.pumpAndSettle();
    expect(find.byType(EditorPickManageScreen), findsNothing);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final role in ['AUDIENCE', 'CURATOR', null]) {
    testWidgets('editor pick management stays hidden for ${role ?? 'guest'}', (
      tester,
    ) async {
      await pumpProfile(tester, role: role);
      expect(find.text('에디터픽 관리'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
