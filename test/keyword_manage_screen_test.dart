import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/models/keyword_model.dart';
import 'package:muntum/screens/mypage/manager/components/keyword_edit_sheet.dart';
import 'package:muntum/screens/mypage/manager/components/keyword_manage_card.dart';
import 'package:muntum/screens/mypage/manager/keyword_manage_screen.dart';
import 'package:muntum/stores/auth_state.dart';
import 'support/keyword_management_fake.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('SUIT');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/SUIT-$weight.ttf'));
    }
    await font.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  setUp(
    () => AuthState.instance.replace(
      accessToken: 'test-token',
      role: 'MANAGER',
      userId: 'manager-test',
    ),
  );
  tearDown(() => AuthState.instance.clear());

  Future<void> pump(
    WidgetTester tester,
    FakeKeywordManagementService service, {
    Size size = const Size(390, 844),
    double textScale = 1,
    double topInset = 50,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = FakeViewPadding(top: topInset, bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (_, _) => RepaintBoundary(
          key: const ValueKey('keyword-preview'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: KeywordManageScreen(service: service),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (Platform.environment['MUNTUM_KEYWORD_CAPTURE'] != '1') return;
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('keyword-preview')),
      );
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '/tmp/muntum-keywords-$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> openAdd(WidgetTester tester) async {
    await tester.tap(find.byTooltip('키워드 추가'));
    await tester.pumpAndSettle();
  }

  Future<void> openEdit(WidgetTester tester) async {
    await tester.tap(find.byTooltip('가만히 못 있는 편 수정'));
    await tester.pumpAndSettle();
  }

  void keyboard(WidgetTester tester) {
    tester.view.padding = const FakeViewPadding(top: 50);
    tester.view.viewInsets = const FakeViewPadding(bottom: 291);
  }

  for (final topInset in [0.0, 24.0, 62.0]) {
    testWidgets('header uses existing fixed spacing with inset $topInset', (
      tester,
    ) async {
      await pump(tester, FakeKeywordManagementService(), topInset: topInset);
      final appBar = find.byType(AppBarWidget);
      expect(tester.getTopLeft(appBar).dy, 50);
      expect(tester.getSize(appBar).height, 64);
      expect(
        find.ancestor(of: appBar, matching: find.byType(SafeArea)),
        findsNothing,
      );
      final header = find.byKey(const ValueKey('keyword-manage-header'));
      expect(tester.getTopLeft(header), Offset.zero);
      expect(tester.getSize(header).height, 114);
      expect(tester.widget<ColoredBox>(header).color, AppColors.white);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('server list has design geometry and searches all loaded names', (
    tester,
  ) async {
    final service = FakeKeywordManagementService(count: 30);
    await pump(tester, service);
    expect(find.text('30개'), findsOneWidget);
    expect(
      tester.getSize(find.byType(KeywordManageCard).first),
      const Size(350, 50),
    );
    expect(tester.getTopLeft(find.byType(KeywordManageCard).first).dx, 20);
    final firstTop = tester.getTopLeft(find.byType(KeywordManageCard).first).dy;
    final secondTop = tester
        .getTopLeft(find.byType(KeywordManageCard).at(1))
        .dy;
    expect(secondTop - firstTop, 60);
    expect(
      tester.getSize(find.byType(FloatingActionButton)),
      const Size(48, 48),
    );
    await capture(tester, 'list-phone');
    await tester.tap(find.byTooltip('키워드 검색'));
    await tester.pumpAndSettle();
    expect(find.text('키워드를 검색해주세요.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '키워드 29');
    await tester.pumpAndSettle();
    expect(find.text('1개'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(KeywordManageCard),
        matching: find.text('키워드 29'),
      ),
      findsOneWidget,
    );
    expect(find.text('가만히 못 있는 편'), findsNothing);
    expect(service.listCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'add autofocuses one name input, clears it, and reports server success',
    (tester) async {
      final service = FakeKeywordManagementService();
      await pump(tester, service);
      await openAdd(tester);
      expect(find.byType(TextField), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue,
      );
      keyboard(tester);
      await tester.pumpAndSettle();
      final decorator = find.descendant(
        of: find.byType(TextField),
        matching: find.byType(InputDecorator),
      );
      expect(tester.getSize(decorator).height, 48);
      await capture(tester, 'add-empty');
      await tester.enterText(find.byType(TextField), '지울 이름');
      await tester.pump();
      await tester.tap(find.byTooltip('입력 지우기'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await tester.enterText(find.byType(TextField), '익숙한 것을 새롭게');
      await tester.pumpAndSettle();
      await capture(tester, 'add-filled');
      await tester.tap(find.text('추가하기'));
      await tester.pumpAndSettle();
      expect(service.createCalls, 1);
      expect(service.lastName, '익숙한 것을 새롭게');
      expect(find.byType(KeywordEditSheet), findsNothing);
      expect(find.text('4개'), findsOneWidget);
      expect(find.text('익숙한 것을 새롭게'), findsOneWidget);
      expect(find.text('키워드가 추가되었습니다.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'blank input and duplicate failure keep the sheet and entered name',
    (tester) async {
      final service = FakeKeywordManagementService();
      await pump(tester, service);
      await openAdd(tester);
      await tester.tap(find.text('추가하기'));
      await tester.pumpAndSettle();
      expect(service.createCalls, 0);
      expect(find.text('키워드는 1~50자로 입력해주세요.'), findsOneWidget);
      service.mutationError = const ApiException(
        code: 'KEYWORD_NAME_ALREADY_EXISTS',
        message: '이미 존재하는 키워드명입니다.',
      );
      await tester.enterText(find.byType(TextField), '중복 키워드');
      await tester.tap(find.text('추가하기'));
      await tester.pumpAndSettle();
      expect(find.text('이미 존재하는 키워드명입니다.'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '중복 키워드',
      );
      expect(find.byType(KeywordEditSheet), findsOneWidget);
      expect(find.text('키워드가 추가되었습니다.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'save waits for current detail and preserves a draft typed during loading',
    (tester) async {
      final service = FakeKeywordManagementService()
        ..pendingDetail = Completer<KeywordModel>();
      await pump(tester, service);
      await openEdit(tester);
      await tester.enterText(find.byType(TextField), '새 이름');
      await tester.tap(find.text('저장하기'));
      await tester.pumpAndSettle();
      expect(service.renameCalls, 0);
      service.pendingDetail!.complete(
        const KeywordModel(
          id: 'keyword-0',
          name: '서버의 최신 이름',
          type: '상황',
          category: '새 분류',
          description: '최신 설명',
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '새 이름',
      );
      await tester.tap(find.text('저장하기'));
      await tester.pumpAndSettle();
      expect(service.original!.type, '상황');
      expect(service.original!.description, '최신 설명');
      expect(service.original!.category, '새 분류');
      expect(find.text('새 이름'), findsOneWidget);
      expect(find.text('키워드가 수정되었습니다.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'edit and deletion cancellations do not write, confirmed deletion updates count',
    (tester) async {
      final service = FakeKeywordManagementService();
      await pump(tester, service);
      await openEdit(tester);
      keyboard(tester);
      await tester.pumpAndSettle();
      await capture(tester, 'edit');
      await tester.tap(find.byTooltip('키워드 삭제'));
      await tester.pumpAndSettle();
      expect(find.text('‘가만히 못 있는 편’\n키워드를 삭제할까요?'), findsOneWidget);
      await capture(tester, 'delete-confirmation');
      await tester.tap(
        find.descendant(of: find.byType(Dialog), matching: find.text('취소')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(KeywordEditSheet), findsOneWidget);
      expect(service.deleteCalls, 0);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(service.renameCalls, 0);
      expect(find.byType(KeywordEditSheet), findsNothing);
      await openEdit(tester);
      await tester.tap(find.byTooltip('키워드 삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제').last);
      await tester.pumpAndSettle();
      expect(service.deleteCalls, 1);
      expect(find.text('2개'), findsOneWidget);
      expect(find.text('가만히 못 있는 편'), findsNothing);
      expect(find.text('키워드가 삭제되었습니다.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'in-use deletion error never removes the record or shows a success toast',
    (tester) async {
      final service = FakeKeywordManagementService()
        ..mutationError = const ApiException(
          code: 'KEYWORD_IN_USE',
          message: '사용 중인 키워드는 삭제할 수 없습니다.',
        );
      await pump(tester, service);
      await openEdit(tester);
      await tester.tap(find.byTooltip('키워드 삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제').last);
      await tester.pumpAndSettle();
      expect(find.byType(KeywordEditSheet), findsOneWidget);
      expect(find.text('사용 중인 키워드는 삭제할 수 없습니다.'), findsOneWidget);
      expect(service.keywords.length, 3);
      expect(find.text('키워드가 삭제되었습니다.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('rapid submit cannot issue duplicate create requests', (
    tester,
  ) async {
    final service = FakeKeywordManagementService()
      ..pendingSave = Completer<KeywordModel>();
    await pump(tester, service);
    await openAdd(tester);
    await tester.enterText(find.byType(TextField), '하나만 추가');
    await tester.tap(find.text('추가하기'));
    await tester.tap(find.text('추가하기'));
    await tester.pumpAndSettle();
    expect(service.createCalls, 1);
    expect(find.text('처리 중…'), findsOneWidget);
    service.pendingSave!.complete(
      const KeywordModel(id: 'new-one', name: '하나만 추가'),
    );
    await tester.pumpAndSettle();
    expect(find.text('4개'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading, error retry, and empty states keep the static header', (
    tester,
  ) async {
    final service = FakeKeywordManagementService()
      ..pendingList = Completer<List<KeywordModel>>();
    await pump(tester, service);
    expect(find.text('키워드 관리'), findsOneWidget);
    expect(find.byType(SkeletonBlock), findsWidgets);
    service.pendingList!.completeError(const ApiException(message: '목록 조회 실패'));
    await tester.pumpAndSettle();
    expect(find.text('목록 조회 실패\n다시 시도'), findsOneWidget);
    service.pendingList = null;
    service.keywords.clear();
    await tester.tap(find.text('목록 조회 실패\n다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('0개'), findsOneWidget);
    expect(find.text('등록된 키워드가 없어요.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final role in ['AUDIENCE', 'CURATOR', 'guest']) {
    testWidgets('$role cannot trigger management reads', (tester) async {
      if (role == 'guest') {
        AuthState.instance.clear();
      } else {
        AuthState.instance.update(role: role);
      }
      final service = FakeKeywordManagementService();
      await pump(tester, service);
      expect(service.listCalls, 0);
      expect(find.byType(FloatingActionButton), findsNothing);
    });
  }

  testWidgets('late list results cannot reappear after authority is lost', (
    tester,
  ) async {
    final service = FakeKeywordManagementService()
      ..pendingList = Completer<List<KeywordModel>>();
    await pump(tester, service);
    AuthState.instance.clear();
    service.pendingList!.complete(service.keywords);
    await tester.pumpAndSettle();
    expect(find.text('키워드 관리'), findsNothing);
    expect(find.byType(KeywordManageCard), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(320, 640), const Size(1024, 1366)]) {
    testWidgets('list and keyboard editor fit $size with large text', (
      tester,
    ) async {
      await pump(
        tester,
        FakeKeywordManagementService(),
        size: size,
        textScale: 1.5,
      );
      expect(tester.takeException(), isNull);
      await openAdd(tester);
      keyboard(tester);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '긴 키워드도 안전하게 입력');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('추가하기'));
      await capture(tester, size.width == 320 ? 'small-phone' : 'tablet');
      expect(tester.takeException(), isNull);
    });
  }
}
