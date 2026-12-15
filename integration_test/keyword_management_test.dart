import 'dart:io';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/keyboard_dismiss_actions.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/models/keyword_type.dart';
import 'package:muntum/screens/mypage/manager/components/keyword_edit_sheet.dart';
import 'package:muntum/screens/mypage/manager/components/keyword_manage_card.dart';
import 'package:muntum/screens/mypage/manager/keyword_manage_screen.dart';
import 'package:muntum/stores/auth_state.dart';
import '../test/support/keyword_management_fake.dart';

// This test only changes in-memory fixture data, never the production backend.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(WidgetTester tester, bool Function() condition) async {
    final deadline = DateTime.now().add(const Duration(seconds: 12));
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Native state did not arrive within 12 seconds.');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> start(
    WidgetTester tester,
    FakeKeywordManagementService service, {
    bool manager = true,
    double textScale = 1,
  }) async {
    AuthState.instance.replace(
      accessToken: 'integration-fixture-only',
      userId: 'fixture-manager',
      role: manager ? 'MANAGER' : 'AUDIENCE',
    );
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          builder: (context, child) => KeyboardDismissActions(
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
          ),
          home: KeywordManageScreen(service: service),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pump();
    }
  }

  Future<void> openAdd(WidgetTester tester) async {
    await tester.tap(find.byTooltip('키워드 추가'));
    await tester.pumpAndSettle();
    await waitFor(tester, () => tester.view.viewInsets.bottom > 0);
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
      isTrue,
    );
    final button = tester.getBottomRight(find.text('추가하기'));
    final keyboardTop =
        (tester.view.physicalSize.height - tester.view.viewInsets.bottom) /
        tester.view.devicePixelRatio;
    expect(button.dy, lessThan(keyboardTop));
    expect(tester.takeException(), isNull);
  }

  tearDown(() => AuthState.instance.clear());

  testWidgets(
    'Native list, real IME, name input, type selection, create, search and back',
    (tester) async {
      final service = FakeKeywordManagementService(count: 30);
      await start(tester, service);
      final originalFab = tester.getRect(find.byType(FloatingActionButton));
      expect(find.text('30개'), findsOneWidget);
      await binding.takeScreenshot('01-list');
      await openAdd(tester);
      await binding.takeScreenshot('02-add-keyboard');
      await tester.enterText(find.byType(TextField), '지울 이름');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('입력 지우기'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue,
      );
      expect(tester.view.viewInsets.bottom, greaterThan(0));
      await tester.enterText(find.byType(TextField), '익숙한 것을 새롭게');
      await tester.tap(find.byKey(const ValueKey('keyword-type-subject')));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('03-add-filled');
      await tester.tap(find.text('추가하기'));
      await tester.pumpAndSettle();
      expect(service.createCalls, 1);
      expect(service.lastType, KeywordType.subject);
      expect(find.byType(KeywordEditSheet), findsNothing);
      expect(find.text('31개'), findsOneWidget);
      expect(find.text('키워드가 추가되었습니다.'), findsOneWidget);
      expect(tester.getRect(find.byType(FloatingActionButton)), originalFab);
      expect(
        tester
            .getRect(find.byKey(const ValueKey('keyword-toast-overlay')))
            .overlaps(originalFab),
        isTrue,
      );
      await binding.takeScreenshot('14-created-toast-overlay');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('keyword-toast-overlay')), findsNothing);
      expect(tester.getRect(find.byType(FloatingActionButton)), originalFab);
      await binding.takeScreenshot('17-overlay-cleared-fab');
      await tester.tap(find.byTooltip('키워드 검색'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '익숙한 것을 새롭게');
      await tester.pumpAndSettle();
      expect(find.text('1개'), findsOneWidget);
      expect(find.byType(KeywordManageCard), findsOneWidget);
      await binding.takeScreenshot('04-search');
      tester.widget<AppBarWidget>(find.byType(AppBarWidget)).onLeadingTap!();
      await tester.pumpAndSettle();
      expect(find.text('키워드 관리'), findsOneWidget);
      await openAdd(tester);
      tester.widget<TextField>(find.byType(TextField)).focusNode!.unfocus();
      await waitFor(tester, () => tester.view.viewInsets.bottom == 0);
      // Close the IME before exercising route-back, independent of the platform.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(KeywordEditSheet), findsNothing);
      expect(find.byType(KeywordManageScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Native edit changes type, keeps metadata, and confirms fixture deletion',
    (tester) async {
      final service = FakeKeywordManagementService();
      await start(tester, service);
      final originalFab = tester.getRect(find.byType(FloatingActionButton));
      await tester.tap(find.byTooltip('가만히 못 있는 편 수정'));
      await tester.pumpAndSettle();
      await waitFor(tester, () => tester.view.viewInsets.bottom > 0);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '가만히 못 있는 편',
      );
      await binding.takeScreenshot('05-edit-keyboard');
      await tester.enterText(find.byType(TextField), '수정한 키워드');
      await tester.tap(find.byKey(const ValueKey('keyword-type-situation')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('저장하기'));
      await tester.pumpAndSettle();
      expect(service.renameCalls, 1);
      expect(service.original!.type, '테마');
      expect(service.lastType, KeywordType.situation);
      expect(service.keywords.first.type, '상황');
      expect(service.original!.category, '체험/활동');
      expect(find.text('키워드가 수정되었습니다.'), findsOneWidget);
      expect(tester.getRect(find.byType(FloatingActionButton)), originalFab);
      expect(
        tester
            .getRect(find.byKey(const ValueKey('keyword-toast-overlay')))
            .overlaps(originalFab),
        isTrue,
      );
      await binding.takeScreenshot('15-updated-toast-overlay');
      await tester.tap(find.byTooltip('수정한 키워드 수정'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('키워드 삭제'));
      await tester.pumpAndSettle();
      expect(find.text('‘수정한 키워드’\n키워드를 삭제할까요?'), findsOneWidget);
      await binding.takeScreenshot('06-delete-confirmation');
      await tester.tap(
        find.descendant(of: find.byType(Dialog), matching: find.text('취소')),
      );
      await tester.pumpAndSettle();
      expect(service.deleteCalls, 0);
      expect(find.byType(KeywordEditSheet), findsOneWidget);
      await tester.tap(find.byTooltip('키워드 삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제').last);
      await tester.pumpAndSettle();
      expect(service.deleteCalls, 1);
      expect(find.text('2개'), findsOneWidget);
      expect(find.text('키워드가 삭제되었습니다.'), findsOneWidget);
      expect(tester.getRect(find.byType(FloatingActionButton)), originalFab);
      expect(
        tester
            .getRect(find.byKey(const ValueKey('keyword-toast-overlay')))
            .overlaps(originalFab),
        isTrue,
      );
      await binding.takeScreenshot('16-deleted-toast-overlay');
      await binding.takeScreenshot('07-delete-success');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Native duplicate and in-use errors never show false success', (
    tester,
  ) async {
    final service = FakeKeywordManagementService()
      ..mutationError = const ApiException(
        code: 'KEYWORD_NAME_ALREADY_EXISTS',
        message: '이미 존재하는 키워드명입니다.',
      );
    await start(tester, service);
    await openAdd(tester);
    await tester.enterText(find.byType(TextField), '중복 키워드');
    await tester.tap(find.byKey(const ValueKey('keyword-type-theme')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('추가하기'));
    await tester.pumpAndSettle();
    expect(find.text('이미 존재하는 키워드명입니다.'), findsOneWidget);
    expect(find.byType(KeywordEditSheet), findsOneWidget);
    expect(find.text('키워드가 추가되었습니다.'), findsNothing);
    await binding.takeScreenshot('08-duplicate-error');
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    service.mutationError = const ApiException(
      code: 'KEYWORD_IN_USE',
      message: '사용 중인 키워드는 삭제할 수 없습니다.',
    );
    await tester.tap(find.byTooltip('가만히 못 있는 편 수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('키워드 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제').last);
    await tester.pumpAndSettle();
    expect(find.text('사용 중인 키워드는 삭제할 수 없습니다.'), findsOneWidget);
    expect(service.keywords.length, 3);
    expect(find.text('키워드가 삭제되었습니다.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Native large text and keyboard keep name, type chips and save legible',
    (tester) async {
      await start(tester, FakeKeywordManagementService(), textScale: 1.5);
      await openAdd(tester);
      await tester.enterText(find.byType(TextField), '큰 글자 입력도 정상 표시');
      await tester.pumpAndSettle();
      await binding.takeScreenshot('09-large-text-keyboard');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Native non-manager cannot expose management UI or issue reads', (
    tester,
  ) async {
    final service = FakeKeywordManagementService();
    await start(tester, service, manager: false);
    expect(service.listCalls, 0);
    expect(find.text('키워드 관리'), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
  });
}
