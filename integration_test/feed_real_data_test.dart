import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/cards/map_horizontal_card.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/home/components/feed/curator_feed_card.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_card.dart';
import 'package:muntum/screens/home/editor_pick_detail_screen.dart';
import 'package:muntum/screens/home/editor_pick_list_screen.dart';
import 'package:muntum/screens/home/feed_screen.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_image_field.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_manage_card.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_edit_screen.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_manage_screen.dart';
import 'package:muntum/services/curation_service.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/stores/auth_state.dart';

/// The host only permits listed GET routes; credentials never enter this app.
class _ReadOnlyApi extends ApiClient {
  final http = HttpClient();
  final responses = <String, Map<String, dynamic>>{};
  final statuses = <int>[];
  Completer<void>? hold;
  var heldReads = 0;
  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    final uri = Uri.http(
      '127.0.0.1:${const String.fromEnvironment('FEED_READ_PORT')}',
      '/${const String.fromEnvironment('FEED_READ_NONCE')}',
      {
        'path': path,
        'authorized': '$authorized',
        for (final entry in (queryParameters ?? <String, dynamic>{}).entries)
          if (entry.value != null) entry.key: entry.value.toString(),
      },
    );
    final request = await http.getUrl(uri);
    final response = await request.close().timeout(const Duration(seconds: 20));
    final body =
        jsonDecode(await utf8.decodeStream(response)) as Map<String, dynamic>;
    statuses.add(response.statusCode);
    if (response.statusCode != 200) {
      throw ApiException(
        statusCode: response.statusCode,
        message: body['message'] as String? ?? '조회 실패',
      );
    }
    responses[path] = body;
    if (hold != null) {
      heldReads++;
      await hold!.future;
    }
    return body;
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  tearDown(AuthState.instance.clear);
  Future<void> waitFor(WidgetTester tester, bool Function() condition) async {
    final deadline = DateTime.now().add(const Duration(seconds: 35));
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Live data or image did not arrive.');
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  bool decoded(Finder parent) => find
      .descendant(
        of: parent,
        matching: find.byWidgetPredicate(
          (widget) => widget is RawImage && widget.image != null,
        ),
      )
      .evaluate()
      .isNotEmpty;
  Future<void> show(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: Scaffold(body: page),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot(name);
  }

  testWidgets(
    'real feed and editor screens render API images with GET-only refresh',
    (tester) async {
      final api = _ReadOnlyApi();
      addTearDown(() => api.http.close(force: true));
      final editors = EditorPickService(client: api);
      AuthState.instance.clear();
      await show(
        tester,
        FeedScreen(
          isActive: true,
          service: editors,
          curationService: CurationService(client: api),
        ),
      );
      await waitFor(
        tester,
        () =>
            find.byType(EditorPickCard).evaluate().isNotEmpty &&
            find.byType(CuratorFeedCard).evaluate().isNotEmpty,
      );
      final cover = find.byType(EditorPickCard).first;
      await waitFor(tester, () => decoded(cover));
      final initialTitle = tester.widget<EditorPickCard>(cover).pick.title;
      final firstPost = tester
          .widget<CuratorFeedCard>(find.byType(CuratorFeedCard).first)
          .post;
      expect(
        firstPost.title,
        (api.responses['/api/v1/curations']!['data']['content'] as List)
            .first['tagline'],
      );
      await capture(tester, '01-live-feed-cover');

      api.hold = Completer<void>();
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await waitFor(tester, () => api.heldReads == 2);
      expect(find.text(initialTitle), findsOneWidget);
      expect(find.text(firstPost.title), findsOneWidget);
      expect(decoded(cover), isTrue);
      await capture(tester, '02-live-feed-refresh-retained');
      api.hold!.complete();
      await refresh;
      api.hold = null;
      await tester.pumpAndSettle();
      final firstCard = find.byKey(ValueKey('feed-note-${firstPost.id}'));
      await tester.ensureVisible(firstCard);
      await waitFor(tester, () => decoded(firstCard));
      await capture(tester, '03-live-public-curation');

      final vertical = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const PageStorageKey('feed-content')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      vertical.position.jumpTo(0);
      await tester.pumpAndSettle();
      final horizontal = find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.right,
          )
          .first;
      final horizontalState = tester.state<ScrollableState>(horizontal);
      horizontalState.position.jumpTo(horizontalState.position.maxScrollExtent);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('editor-picks-see-all')));
      await waitFor(
        tester,
        () =>
            find.byType(EditorPickListScreen).evaluate().isNotEmpty &&
            find.byType(EditorPickCard).evaluate().isNotEmpty &&
            decoded(find.byType(EditorPickCard).first),
      );
      await capture(tester, '04-live-editor-list');
      await tester.tap(find.byType(EditorPickCard).first);
      await waitFor(
        tester,
        () =>
            find.byType(EditorPickDetailScreen).evaluate().isNotEmpty &&
            find.byType(MapHorizontalCard).evaluate().isNotEmpty &&
            decoded(find.byType(EditorPickDetailScreen)),
      );
      await capture(tester, '05-live-editor-detail');
      await tester.ensureVisible(find.byType(MapHorizontalCard).first);
      await capture(tester, '06-live-editor-programs');

      await tester.pumpWidget(const SizedBox.shrink());
      AuthState.instance.replace(
        accessToken: 'host-read-only-session',
        userId: 'host-reader',
        role: 'MANAGER',
      );
      await show(tester, EditorPickManageScreen(service: editors));
      await waitFor(
        tester,
        () =>
            find.byType(EditorPickManageCard).evaluate().isNotEmpty &&
            decoded(find.byType(EditorPickManageCard).first),
      );
      await capture(tester, '07-live-manager-cover');
      await tester.tap(find.byTooltip('에디터픽 더보기').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('수정하기'));
      await waitFor(
        tester,
        () =>
            find.byType(EditorPickEditScreen).evaluate().isNotEmpty &&
            find.byType(EditorPickImageField).evaluate().isNotEmpty &&
            decoded(find.byType(EditorPickImageField)),
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        initialTitle,
      );
      await capture(tester, '08-live-manager-edit-cover');
      expect(api.statuses.every((status) => status == 200), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
    skip: const String.fromEnvironment('FEED_READ_PORT') == '',
  );
}
