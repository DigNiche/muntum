import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/screens/mypage/manager/program_manage_screen.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/app_toast_content.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/components/filter_chip.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/models/keyword_model.dart';
import 'package:muntum/models/keyword_type.dart';
import 'package:muntum/screens/mypage/manager/components/keyword_edit_sheet.dart';
import 'package:muntum/screens/mypage/manager/components/keyword_manage_card.dart';
import 'package:muntum/screens/mypage/manager/keyword_manage_screen.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/utils/app_toast.dart';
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

  Future<void> selectType(WidgetTester tester, KeywordType type) async {
    await tester.tap(find.byKey(ValueKey('keyword-type-${type.name}')));
    await tester.pumpAndSettle();
  }

  FilterChipWidget typeChip(WidgetTester tester, KeywordType type) =>
      tester.widget<FilterChipWidget>(
        find.descendant(
          of: find.byKey(ValueKey('keyword-type-${type.name}')),
          matching: find.byType(FilterChipWidget),
        ),
      );

  void keyboard(WidgetTester tester) {
    tester.view.padding = const FakeViewPadding(top: 50);
    tester.view.viewInsets = const FakeViewPadding(bottom: 291);
  }

  for (final size in [
    const Size(390, 844),
    const Size(320, 640),
    const Size(1024, 1366),
  ]) {
    for (final action in ['add', 'edit', 'delete']) {
      testWidgets('$action toast overlays the stationary FAB at $size', (
        tester,
      ) async {
        final service = FakeKeywordManagementService();
        await pump(
          tester,
          service,
          size: size,
          textScale: size.width == 390 ? 1 : 1.5,
        );
        final fab = find.byType(FloatingActionButton);
        final original = tester.getRect(fab);
        if (action == 'add') {
          await openAdd(tester);
          await tester.enterText(find.byType(TextField), '토스트 확인');
          await selectType(tester, KeywordType.subject);
          await tester.tap(find.text('추가하기'));
        } else {
          await openEdit(tester);
          if (action == 'edit') {
            await tester.tap(find.text('저장하기'));
          } else {
            await tester.tap(find.byTooltip('키워드 삭제'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('삭제').last);
          }
        }
        await tester.pumpAndSettle();
        final toast = find.byKey(const ValueKey('keyword-toast-overlay'));
        expect(toast, findsOneWidget);
        expect(
          DefaultTextStyle.of(tester.element(toast)).style.decoration,
          isNot(TextDecoration.underline),
        );
        expect(find.byType(SnackBar), findsNothing);
        expect(
          tester.widget<AppToastContent>(toast).showIcon,
          action != 'delete',
        );
        expect(tester.getRect(fab), original);
        expect(tester.getRect(toast).overlaps(original), isTrue);
        expect(tester.getBottomRight(toast).dy, closeTo(original.bottom, 0.1));
        expect(tester.getBottomRight(toast).dy, lessThanOrEqualTo(size.height));
        if (size.width == 390) await capture(tester, 'toast-overlay-$action');
        await tester.tapAt(original.center);
        await tester.pumpAndSettle();
        expect(find.byType(KeywordEditSheet), findsNothing);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(toast, findsNothing);
        expect(tester.getRect(fab), original);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('overlay is removed immediately when management access is lost', (
    tester,
  ) async {
    await pump(tester, FakeKeywordManagementService());
    await openEdit(tester);
    await tester.tap(find.text('저장하기'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('keyword-toast-overlay')), findsOneWidget);
    AuthState.instance.clear();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('keyword-toast-overlay')), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('disposing the page cancels its overlay timer', (tester) async {
    await pump(tester, FakeKeywordManagementService());
    await openEdit(tester);
    await tester.tap(find.text('저장하기'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(AppToastContent), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'shared toast keeps its existing floating behavior unless explicitly changed',
    (tester) async {
      await pump(tester, FakeKeywordManagementService());
      final original = tester.getRect(find.byType(FloatingActionButton));
      showAppToast(tester.element(find.byType(KeywordManageScreen)), '공통 토스트');
      await tester.pumpAndSettle();
      final toast = find.byType(SnackBar);
      expect(
        tester.widget<SnackBar>(toast).behavior,
        SnackBarBehavior.floating,
      );
      expect(tester.getBottomRight(toast).dy, lessThanOrEqualTo(original.top));
      expect(tester.getRect(find.byType(FloatingActionButton)), original);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'toast content matches Figma padding, radius, blur, color and optional icon spacing',
    (tester) async {
      await pump(tester, FakeKeywordManagementService());
      Future<void> pumpToast({bool showIcon = true}) async {
        await tester.pumpWidget(
          ScreenUtilPlusInit(
            designSize: const Size(390, 844),
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (_, _) => MaterialApp(
              theme: AppTheme.light,
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 350,
                    child: AppToastContent(
                      message: '키워드가 추가되었습니다.',
                      showIcon: showIcon,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpToast();
      final toast = find.byType(AppToastContent);
      expect(tester.getSize(toast).width, 350);
      expect(tester.getSize(toast).height, closeTo(48, 1));
      expect(
        tester.widget<ClipRRect>(find.byType(ClipRRect)).borderRadius,
        BorderRadius.circular(8),
      );
      expect(
        tester
            .widget<BackdropFilter>(find.byType(BackdropFilter))
            .filter
            .toString(),
        ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6).toString(),
      );
      final row = tester.widget<Row>(
        find.descendant(of: toast, matching: find.byType(Row)),
      );
      expect((row.children[0] as Container).decoration, isA<BoxDecoration>());
      expect(
        ((row.children[0] as Container).decoration as BoxDecoration).color,
        AppColors.primary600,
      );
      expect((row.children[1] as SizedBox).width, 10);
      final surface = tester.widget<Container>(
        find.descendant(
          of: toast,
          matching: find.byWidgetPredicate(
            (widget) => widget is Container && widget.padding != null,
          ),
        ),
      );
      expect(
        surface.padding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      );
      expect((surface.decoration as BoxDecoration).color, AppColors.dimStrong);
      await pumpToast(showIcon: false);
      final iconlessRow = tester.widget<Row>(
        find.descendant(
          of: find.byType(AppToastContent),
          matching: find.byType(Row),
        ),
      );
      expect(iconlessRow.children, hasLength(1));
      expect(
        tester.getTopLeft(find.text('키워드가 추가되었습니다.')).dx -
            tester.getTopLeft(find.byType(AppToastContent)).dx,
        16,
      );
      expect(tester.takeException(), isNull);
    },
  );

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

  testWidgets(
    'count opens linked programs without actions and refreshes total',
    (tester) async {
      final service = _LinkedPrograms();
      await pump(tester, service);
      final button = find.byKey(const ValueKey('keyword-programs-keyword-0'));
      expect(
        find.descendant(of: button, matching: find.text('3')),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(service.detailCalls, 0);
      expect(service.requests.last, ('keyword-0', 0, 20));
      expect(find.byType(ProgramManageScreen), findsOneWidget);
      expect(find.text('가만히 못 있는 편'), findsOneWidget);
      expect(find.text('3개'), findsOneWidget);
      expect(find.text('전시 2'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byKey(const Key('program-manage-search')), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNothing);
      service.total = 0;
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: button, matching: find.text('0')),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('연결된 프로그램이 없어요.'), findsOneWidget);
    },
  );

  testWidgets('linked program failure retries and scroll loads page two', (
    tester,
  ) async {
    final service = _LinkedPrograms()
      ..total = 21
      ..fail = true;
    await pump(tester, service);
    await tester.tap(find.byKey(const ValueKey('keyword-programs-keyword-0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('다시 시도'), findsOneWidget);
    service.fail = false;
    await tester.tap(find.textContaining('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('21개'), findsOneWidget);
    final scroll = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(service.requests.last, ('keyword-0', 1, 20));
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('전시 20'), findsOneWidget);
    AuthState.instance.clear();
    await tester.pumpAndSettle();
    expect(find.byType(ProgramManageScreen), findsNothing);
  });

  testWidgets('server list has design geometry and searches all loaded names', (
    tester,
  ) async {
    final service = FakeKeywordManagementService(count: 30);
    await pump(tester, service);
    expect(find.text('30개'), findsOneWidget);
    expect(
      tester.getSize(find.byType(KeywordManageCard).first),
      const Size(350, 58),
    );
    expect(tester.getTopLeft(find.byType(KeywordManageCard).first).dx, 20);
    final firstTop = tester.getTopLeft(find.byType(KeywordManageCard).first).dy;
    final secondTop = tester
        .getTopLeft(find.byType(KeywordManageCard).at(1))
        .dy;
    expect(secondTop - firstTop, 68);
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

  for (final target in ['name', 'empty area', 'pencil']) {
    testWidgets('keyword $target opens the same editor exactly once', (
      tester,
    ) async {
      final service = FakeKeywordManagementService();
      await pump(tester, service);
      final card = find.byKey(const ValueKey('keyword-keyword-0'));
      if (target == 'name') {
        await tester.tap(find.text('가만히 못 있는 편'));
      } else if (target == 'empty area') {
        final bounds = tester.getRect(card);
        await tester.tapAt(Offset(bounds.right - 60, bounds.top + 5));
      } else {
        await tester.tap(find.byTooltip('가만히 못 있는 편 수정'));
      }
      await tester.pumpAndSettle();

      expect(find.byType(KeywordEditSheet), findsOneWidget);
      expect(find.text('키워드 수정'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '가만히 못 있는 편',
      );
      expect(service.detailCalls, 1);
      expect(service.createCalls, 0);
      expect(service.renameCalls, 0);
      expect(service.deleteCalls, 0);
      expect(tester.takeException(), isNull);
    });
  }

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
      await selectType(tester, KeywordType.theme);
      await tester.pumpAndSettle();
      await capture(tester, 'add-filled');
      await tester.tap(find.text('추가하기'));
      await tester.pumpAndSettle();
      expect(service.createCalls, 1);
      expect(service.lastName, '익숙한 것을 새롭게');
      expect(service.lastType, KeywordType.theme);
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
      await selectType(tester, KeywordType.situation);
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

  for (final scenario in [
    (action: 'add', message: '유효하지 않은 키워드 타입입니다'),
    (action: 'add', message: '서버에서 전달한 새 오류입니다.\n유형을 확인해주세요!'),
    (action: 'edit', message: '서버에서 전달한 수정 오류입니다.'),
    (action: 'delete', message: '서버에서 전달한 삭제 오류입니다.'),
  ]) {
    testWidgets(
      'keyword ${scenario.action} shows the API message verbatim: ${scenario.message}',
      (tester) async {
        final service = FakeKeywordManagementService()
          ..mutationError = ApiException(
            statusCode: 400,
            code: 'SERVER_ERROR_CODE',
            message: scenario.message,
          );
        await pump(tester, service);
        if (scenario.action == 'add') {
          await openAdd(tester);
          await selectType(tester, KeywordType.subject);
        } else {
          await openEdit(tester);
        }
        if (scenario.action == 'delete') {
          await tester.tap(find.byTooltip('키워드 삭제'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('삭제').last);
        } else {
          await tester.enterText(find.byType(TextField), '테스트키워드');
          await tester.tap(
            find.text(scenario.action == 'add' ? '추가하기' : '저장하기'),
          );
        }
        await tester.pumpAndSettle();

        expect(find.text(scenario.message), findsOneWidget);
        expect(
          find.text('[400] (SERVER_ERROR_CODE) ${scenario.message}'),
          findsNothing,
        );
        expect(find.byType(KeywordEditSheet), findsOneWidget);
        expect(
          service.createCalls + service.renameCalls + service.deleteCalls,
          1,
        );
        expect(service.keywords, hasLength(3));
        if (scenario.action != 'delete') {
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            '테스트키워드',
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'type chips use the same rendered size as a standard filter chip',
    (tester) async {
      final service = FakeKeywordManagementService();
      await pump(tester, service);
      await openAdd(tester);
      final chipFinder = find.descendant(
        of: find.byKey(const ValueKey('keyword-type-theme')),
        matching: find.byType(FilterChipWidget),
      );
      final unselectedSize = tester.getSize(chipFinder);
      expect(typeChip(tester, KeywordType.theme).padding, isNull);
      await selectType(tester, KeywordType.theme);
      expect(tester.getSize(chipFinder), unselectedSize);

      await tester.pumpWidget(
        ScreenUtilPlusInit(
          designSize: const Size(390, 844),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (_, _) => MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: FilterChipWidget(
                  text: '테마',
                  textColor: AppColors.gray800,
                  backgroundColor: AppColors.white,
                  outlineColor: AppColors.lineStrong,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(FilterChipWidget)), unselectedSize);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'add has no default type and missing selection never issues a request',
    (tester) async {
      final service = FakeKeywordManagementService();
      await pump(tester, service);
      await openAdd(tester);
      expect(find.byType(FilterChipWidget), findsNWidgets(3));
      for (final type in KeywordType.values) {
        expect(typeChip(tester, type).backgroundColor, AppColors.white);
      }
      await tester.enterText(find.byType(TextField), '유형 선택이 필요한 키워드');
      await tester.tap(find.text('추가하기'));
      await tester.pumpAndSettle();
      expect(find.text('유형을 선택해주세요.'), findsOneWidget);
      expect(service.createCalls, 0);
      await selectType(tester, KeywordType.theme);
      expect(find.text('유형을 선택해주세요.'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue,
      );
      await tester.tap(find.text('추가하기'));
      await tester.pumpAndSettle();
      expect(service.createCalls, 1);
      expect(service.lastType, KeywordType.theme);
      expect(tester.takeException(), isNull);
    },
  );

  for (final selected in KeywordType.values) {
    testWidgets(
      'add chips select exactly one type and submit ${selected.apiValue}',
      (tester) async {
        final service = FakeKeywordManagementService();
        await pump(tester, service);
        await openAdd(tester);
        await selectType(tester, KeywordType.theme);
        await selectType(tester, selected);
        await selectType(tester, selected);
        for (final type in KeywordType.values) {
          expect(
            typeChip(tester, type).backgroundColor,
            type == selected ? AppColors.gray900 : AppColors.white,
          );
        }
        await tester.enterText(find.byType(TextField), '유형별 추가');
        await tester.tap(find.text('추가하기'));
        await tester.pumpAndSettle();
        expect(service.createCalls, 1);
        expect(service.lastType, selected);
        expect(service.keywords.last.type, selected.apiValue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'edit preselects the server type and saves a changed type without losing metadata',
    (tester) async {
      final service = FakeKeywordManagementService();
      await pump(tester, service);
      await openEdit(tester);
      expect(
        typeChip(tester, KeywordType.theme).backgroundColor,
        AppColors.gray900,
      );
      await selectType(tester, KeywordType.situation);
      await tester.tap(find.text('저장하기'));
      await tester.pumpAndSettle();
      expect(service.lastType, KeywordType.situation);
      expect(service.keywords.first.type, '상황');
      expect(service.keywords.first.name, '가만히 못 있는 편');
      expect(service.keywords.first.description, '기존 설명');
      expect(service.keywords.first.category, '체험/활동');
    },
  );

  testWidgets('unknown existing type is not silently replaced with a default', (
    tester,
  ) async {
    final service = FakeKeywordManagementService();
    service.keywords[0] = const KeywordModel(
      id: 'keyword-0',
      name: '유형 없는 키워드',
    );
    await pump(tester, service);
    await tester.tap(find.text('유형 없는 키워드'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장하기'));
    await tester.pumpAndSettle();
    expect(service.renameCalls, 0);
    expect(find.text('유형을 선택해주세요.'), findsOneWidget);
    await selectType(tester, KeywordType.subject);
    await tester.tap(find.text('저장하기'));
    await tester.pumpAndSettle();
    expect(service.renameCalls, 1);
    expect(service.lastType, KeywordType.subject);
  });

  testWidgets(
    'late detail updates the preselected type unless the user has changed it',
    (tester) async {
      final service = FakeKeywordManagementService()
        ..pendingDetail = Completer<KeywordModel>();
      await pump(tester, service);
      await openEdit(tester);
      expect(
        typeChip(tester, KeywordType.theme).backgroundColor,
        AppColors.gray900,
      );
      service.pendingDetail!.complete(
        const KeywordModel(id: 'keyword-0', name: '가만히 못 있는 편', type: '상황'),
      );
      await tester.pumpAndSettle();
      expect(
        typeChip(tester, KeywordType.situation).backgroundColor,
        AppColors.gray900,
      );
      await tester.tap(find.text('저장하기'));
      await tester.pumpAndSettle();
      expect(service.lastType, KeywordType.situation);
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
      await selectType(tester, KeywordType.subject);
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
      expect(service.lastType, KeywordType.subject);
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

  for (final count in [1, 4, 0]) {
    testWidgets(
      '409 K004 shows a temporary toast and keeps the keyword ($count)',
      (tester) async {
        final service = FakeKeywordManagementService()
          ..mutationError = ApiException(
            statusCode: 409,
            code: 'K004',
            message: '삭제 불가',
            body: count == 0
                ? null
                : {
                    'data': {
                      'programCount': count,
                      'programs': List.generate(
                        count,
                        (i) => {'title': i == 0 ? '겸재 정선' : '전시 $i'},
                      ),
                    },
                  },
          );
        await pump(tester, service);
        await openEdit(tester);
        await tester.tap(find.byTooltip('키워드 삭제'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('삭제').last);
        await tester.pumpAndSettle();
        final target = switch (count) {
          1 => '‘겸재 정선’ 프로그램',
          4 => '‘겸재 정선’ 외 3개 프로그램',
          _ => '연결된 프로그램',
        };
        expect(find.text('$target에\n다른 키워드를 추가한 후 삭제해 주세요.'), findsOneWidget);
        expect(
          tester.widget<AppToastContent>(find.byType(AppToastContent)).isError,
          isTrue,
        );
        expect(service.deleteCalls, 1);
        expect(service.keywords, hasLength(3));
        expect(find.byType(KeywordEditSheet), findsOneWidget);
        if (count > 0) await capture(tester, 'blocked-$count');
        await tester.pump(const Duration(seconds: 4));
        expect(find.byType(AppToastContent), findsNothing);
        expect(find.byTooltip('키워드 삭제'), findsOneWidget);
      },
    );
  }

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
    await selectType(tester, KeywordType.theme);
    await tester.tap(find.text('추가하기'));
    await tester.tap(find.text('추가하기'));
    await tester.pumpAndSettle();
    expect(service.createCalls, 1);
    expect(find.text('처리 중…'), findsOneWidget);
    await selectType(tester, KeywordType.subject);
    expect(service.lastType, KeywordType.theme);
    expect(
      typeChip(tester, KeywordType.theme).backgroundColor,
      AppColors.gray900,
    );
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

class _LinkedPrograms extends FakeKeywordManagementService {
  int total = 3;
  bool fail = false;
  final requests = <(String, int, int)>[];
  @override
  Future<PageResponse<ProgramModel>> fetchKeywordPrograms(
    String keywordId, {
    int page = 0,
    int size = 20,
  }) async {
    requests.add((keywordId, page, size));
    if (fail) throw const ApiException(message: '조회 실패', code: 'K001');
    return PageResponse.fromJson({
      'content': [
        for (int i = page * size; i < total && i < (page + 1) * size; i++)
          {'id': 'p$i', 'title': '전시 $i', 'programType': 'EXHIBITION'},
      ],
      'page': page,
      'size': size,
      'totalElements': total,
      'last': (page + 1) * size >= total,
    }, ProgramModel.fromJson);
  }
}
