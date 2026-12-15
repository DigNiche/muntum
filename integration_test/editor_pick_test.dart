import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_card.dart';
import 'package:muntum/screens/home/editor_pick_detail_screen.dart';
import 'package:muntum/screens/home/editor_pick_list_screen.dart';
import 'package:muntum/screens/home/feed_screen.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_edit_screen.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_image_field.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_program_search_sheet.dart';
import 'package:muntum/screens/navigation/main_navigation_screen.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/services/curation_service.dart';
import 'package:muntum/stores/auth_state.dart';
import '../test/support/editor_pick_fixture.dart';
import '../test/support/curation_feed_fixture.dart';

/// Uses a host proxy restricted to public/manager editor-pick GETs; no tokens in files/defines.
class _LiveReadClient extends ApiClient {
  final _http = HttpClient();
  Completer<void>? hold;
  Completer<void>? responseReady;
  final statuses = <int>[];
  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    const port = String.fromEnvironment('EDITOR_READ_PORT');
    const nonce = String.fromEnvironment('EDITOR_READ_NONCE');
    final query = <String, String>{
      'path': path,
      for (final entry in (queryParameters ?? <String, dynamic>{}).entries)
        if (entry.value != null) entry.key: entry.value.toString(),
    };
    final request = await _http.getUrl(
      Uri.http('127.0.0.1:$port', '/$nonce', query),
    );
    final response = await request.close().timeout(const Duration(seconds: 15));
    final body =
        jsonDecode(await utf8.decodeStream(response)) as Map<String, dynamic>;
    statuses.add(response.statusCode);
    if (response.statusCode != 200) {
      throw ApiException(
        statusCode: response.statusCode,
        message: body['message'] as String? ?? '조회 실패',
        code: body['error'] as String?,
      );
    }
    responseReady?.complete();
    await hold?.future;
    return body;
  }

  void close() => _http.close(force: true);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late File imageFile;
  late HttpServer images;
  late String imageUrl;
  var imageReads = 0;
  setUpAll(() async {
    final bytes = (await rootBundle.load(
      'assets/default_profile_img.jpg',
    )).buffer.asUint8List();
    imageFile = File(
      '${Directory.systemTemp.path}/muntum-editor-pick-native-${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await imageFile.writeAsBytes(bytes);
    images = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    imageUrl = 'http://127.0.0.1:${images.port}/qa-cover.jpg';
    images.listen((request) async {
      if (request.method != 'GET' || request.uri.path != '/qa-cover.jpg') {
        request.response.statusCode = 403;
      } else {
        imageReads++;
        request.response.headers.contentType = ContentType('image', 'jpeg');
        request.response.add(bytes);
      }
      await request.response.close();
    });
  });
  tearDownAll(() async {
    await images.close(force: true);
    await imageFile.delete();
  });
  tearDown(AuthState.instance.clear);

  Future<void> show(
    WidgetTester tester,
    Widget page, {
    bool tabBar = false,
  }) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: Scaffold(
            body: page,
            bottomNavigationBar: !tabBar
                ? null
                : SizedBox(
                    height: 84.h,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final tab in [
                          (icon: 'interests.svg', label: '탐색'),
                          (icon: 'page_menu_ios.svg', label: '피드'),
                          (icon: 'location-filled.svg', label: '지도'),
                          (icon: 'scrap-filled.svg', label: '보관함'),
                          (icon: 'profile-filled.svg', label: '프로필'),
                        ])
                          NavTab(
                            icon: tab.icon,
                            text: tab.label,
                            isActive: tab.label == '피드',
                            onTap: () {},
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await binding.takeScreenshot(name);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    // Toast overlays intentionally intercept the covered FAB until dismissed.
    while (finder.hitTestable().evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        fail('The requested control remains covered.');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> waitForEmptyList(WidgetTester tester) async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (find.text('등록된 에디터픽이 없어요.').evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        fail('The live list did not finish loading.');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitForHiddenFeedSection(WidgetTester tester) async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (find
        .byKey(const ValueKey('feed-editor-pick-section'))
        .evaluate()
        .isNotEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        fail('The empty feed section did not disappear after loading.');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets(
    'native public feed, paginated list, detail and API image rendering fixtures',
    (tester) async {
      AuthState.instance.clear();
      final api = EditorPickFixtureApi()..imageUrl = imageUrl;
      final service = EditorPickService(client: api);
      await show(
        tester,
        FeedScreen(
          isActive: true,
          service: service,
          curationService: CurationService(client: CurationFeedFixtureApi()),
        ),
        tabBar: true,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await capture(tester, '01-feed-fixture');
      final carousel = find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.right,
          )
          .first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('editor-picks-see-all')),
        500,
        scrollable: carousel,
      );
      final scroll = tester.state<ScrollableState>(carousel);
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('editor-picks-see-all')));
      expect(find.byType(EditorPickListScreen), findsOneWidget);
      await capture(tester, '02-public-list-fixture');
      await tap(tester, find.byType(EditorPickCard).first);
      expect(find.byType(EditorPickDetailScreen), findsOneWidget);
      await capture(tester, '03-public-detail-fixture');
      expect(find.text('프로그램 1'), findsOneWidget);
      expect(imageReads, greaterThan(0));
      expect(api.writes, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'native manager search, create, edit and confirmed delete use memory-only mutations',
    (tester) async {
      AuthState.instance.replace(
        accessToken: 'fixture',
        userId: 'fixture',
        role: 'MANAGER',
      );
      final api = EditorPickFixtureApi()..imageUrl = imageUrl;
      final service = EditorPickService(client: api);
      await show(
        tester,
        EditorPickManageScreen(
          service: service,
          imagePicker: EditorPickFixturePicker(imageFile.path),
        ),
      );
      await capture(tester, '04-manager-list-fixture');
      await tap(tester, find.byTooltip('에디터픽 검색'));
      await tester.enterText(find.byType(TextField), '에디터픽 2');
      await tester.pump(const Duration(milliseconds: 351));
      await tester.pumpAndSettle();
      await capture(tester, '05-manager-search-fixture');
      tester.widget<AppBarWidget>(find.byType(AppBarWidget)).onLeadingTap!();
      await tester.pump(const Duration(milliseconds: 351));
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('에디터픽 더보기').first);
      await capture(tester, '06-manager-actions-fixture');
      await tap(tester, find.text('수정하기'));
      expect(find.byType(EditorPickEditScreen), findsOneWidget);
      await capture(tester, '07-edit-form-top-fixture');
      await tester.enterText(find.byType(TextField).first, '수정한 에디터픽');
      await tester.ensureVisible(find.text('저장하기'));
      await capture(tester, '08-edit-programs-fixture');
      await tap(tester, find.text('저장하기'));
      expect(api.writes.single.method, 'PUT');
      expect(api.writes.single.paths, isEmpty);
      await tap(tester, find.byTooltip('에디터픽 추가'));
      await capture(tester, '09-create-form-empty-fixture');
      await tap(tester, find.byKey(const ValueKey('editor-pick-add-image')));
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (tester
          .widget<EditorPickImageField>(find.byType(EditorPickImageField))
          .isPicking) {
        if (DateTime.now().isAfter(deadline)) {
          fail('Image preparation timed out.');
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.enterText(find.byType(TextField).first, '테스트 에디터픽 등록');
      await tester.enterText(
        find.byType(TextField).last,
        '운영 데이터가 아닌 메모리 테스트 본문입니다.',
      );
      await tap(tester, find.text('프로그램 추가'));
      expect(find.byType(EditorPickProgramSearchSheet), findsOneWidget);
      await capture(tester, '10-program-search-fixture');
      await tap(tester, find.text('프로그램 1'));
      await tester.ensureVisible(find.text('등록하기'));
      await capture(tester, '11-create-form-filled-fixture');
      await tap(tester, find.text('등록하기'));
      expect(api.writes.last.method, 'POST');
      expect(api.writes.last.paths, [imageFile.path]);
      final managerScroll = find
          .descendant(
            of: find.byType(EditorPickManageScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      tester.state<ScrollableState>(managerScroll).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(api.items, hasLength(8));
      expect(find.text('8개'), findsOneWidget);
      while (find.byType(SnackBar).evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tap(tester, find.byTooltip('에디터픽 더보기').first);
      await tap(tester, find.text('삭제하기'));
      await capture(tester, '12-delete-confirmation-fixture');
      expect(api.deletedIds, isEmpty);
      await tap(tester, find.text('삭제'));
      expect(api.deletedIds, hasLength(1));
      tester.state<ScrollableState>(managerScroll).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.text('7개'), findsOneWidget);
      await capture(tester, '13-delete-toast-fixture');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('native empty, missing detail and non-manager access states', (
    tester,
  ) async {
    AuthState.instance.clear();
    final empty = EditorPickService(client: EditorPickFixtureApi(count: 0));
    await show(
      tester,
      FeedScreen(
        isActive: true,
        service: empty,
        curationService: CurationService(client: CurationFeedFixtureApi()),
      ),
      tabBar: true,
    );
    expect(
      find.byKey(const ValueKey('feed-editor-pick-section')),
      findsNothing,
    );
    expect(find.text('등록된 에디터픽이 없어요.'), findsNothing);
    await capture(tester, '14-feed-empty-fixture');
    await show(
      tester,
      EditorPickListScreen(service: empty, onBack: () {}, onPickTap: (_) {}),
      tabBar: true,
    );
    await capture(tester, '15-public-list-empty-fixture');
    final api = EditorPickFixtureApi()
      ..failure = const ApiException(
        statusCode: 404,
        code: 'EP001',
        message: '존재하지 않는 에디터픽입니다',
      );
    await show(
      tester,
      EditorPickDetailScreen(
        pick: const EditorPickData(id: 'missing', title: '', hasDetails: false),
        service: EditorPickService(client: api),
      ),
    );
    expect(find.textContaining('존재하지 않는 에디터픽입니다'), findsOneWidget);
    await capture(tester, '16-public-detail-missing-fixture');
    await show(tester, EditorPickManageScreen(service: empty));
    expect(find.text('관리자만 이용할 수 있어요.'), findsOneWidget);
    await capture(tester, '17-manager-denied-fixture');
    expect(tester.takeException(), isNull);
  });

  const live = String.fromEnvironment('EDITOR_READ_PORT') != '';
  testWidgets(
    'native real API list reads and refresh retention, with GET-only host proxy',
    (tester) async {
      AuthState.instance.clear();
      final api = _LiveReadClient();
      addTearDown(api.close);
      final service = EditorPickService(client: api);
      await show(
        tester,
        FeedScreen(isActive: true, service: service),
        tabBar: true,
      );
      await waitForHiddenFeedSection(tester);
      expect(find.text('등록된 에디터픽이 없어요.'), findsNothing);
      await capture(tester, '18-live-public-feed-empty');
      api.hold = Completer<void>();
      api.responseReady = Completer<void>();
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      final deadline = DateTime.now().add(const Duration(seconds: 20));
      while (!api.responseReady!.isCompleted) {
        if (DateTime.now().isAfter(deadline)) {
          fail('Read-only refresh timed out.');
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.byKey(const ValueKey('feed-editor-pick-section')),
        findsNothing,
      );
      await capture(tester, '19-live-public-refresh-retained');
      api.hold!.complete();
      await refresh;
      api.hold = null;
      api.responseReady = null;
      await show(
        tester,
        EditorPickListScreen(
          service: service,
          onBack: () {},
          onPickTap: (_) {},
        ),
        tabBar: true,
      );
      await waitForEmptyList(tester);
      await capture(tester, '20-live-public-list-empty');
      AuthState.instance.replace(
        accessToken: 'read-only-host-proxy',
        role: 'MANAGER',
        userId: 'read-only-host-proxy',
      );
      await show(tester, EditorPickManageScreen(service: service));
      await waitForEmptyList(tester);
      expect(find.text('0개'), findsOneWidget);
      await capture(tester, '21-live-manager-list-empty');
      expect(api.statuses.every((status) => status == 200), isTrue);
      // ignore: avoid_print
      print(
        'EDITOR_PICK_LIVE_READ GETs=${api.statuses.length} statuses=${api.statuses} productionWrites=0',
      );
      expect(tester.takeException(), isNull);
    },
    skip: !live,
  );
}
