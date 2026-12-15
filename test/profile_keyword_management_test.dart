import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/screens/mypage/common/profile_screen.dart';
import 'package:muntum/screens/mypage/manager/keyword_manage_screen.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStore.instance.clear();
  });
  tearDown(() => TokenStore.instance.clear());

  Future<void> pumpScreen(
    WidgetTester tester, {
    String? role,
    bool direct = false,
  }) async {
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
        builder: (_, _) => MaterialApp(
          home: direct
              ? const KeywordManageScreen()
              : const Scaffold(body: ProfileScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'manager sees keywords immediately above editor picks and opens management',
    (tester) async {
      await pumpScreen(tester, role: 'MANAGER');
      final tile = find.text('키워드 관리');
      expect(tile, findsOneWidget);
      expect(
        tester.getTopLeft(tile).dy,
        lessThan(tester.getTopLeft(find.text('에디터픽 관리')).dy),
      );
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(KeywordManageScreen), findsOneWidget);
      expect(find.text('키워드 관리'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final header = find.byType(AppBarWidget);
      expect(tester.widget<AppBarWidget>(header).leadingIcon, 'arrow_left.svg');
      await tester.tapAt(tester.getTopLeft(header) + const Offset(24, 32));
      await tester.pumpAndSettle();
      expect(find.byType(KeywordManageScreen), findsNothing);
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final role in ['AUDIENCE', 'CURATOR', null]) {
    testWidgets('keyword management stays hidden for ${role ?? 'guest'}', (
      tester,
    ) async {
      await pumpScreen(tester, role: role);
      expect(find.text('키워드 관리'), findsNothing);
      expect(tester.takeException(), isNull);
    });
    testWidgets(
      'direct page does not expose management content to ${role ?? 'guest'}',
      (tester) async {
        await pumpScreen(tester, role: role, direct: true);
        expect(find.text('키워드 관리'), findsNothing);
        expect(find.byType(AppBarWidget), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('page hides immediately if manager authority is removed', (
    tester,
  ) async {
    await pumpScreen(tester, role: 'MANAGER', direct: true);
    expect(find.text('키워드 관리'), findsOneWidget);
    AuthState.instance.update(role: 'AUDIENCE');
    await tester.pumpAndSettle();
    expect(find.text('키워드 관리'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
