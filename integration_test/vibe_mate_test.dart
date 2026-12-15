import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/constants/app_scroll_behavior.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/home/components/vibe_mate_section.dart';
import 'package:muntum/screens/home/explore_screen.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/services/taste_service.dart';
import 'package:muntum/stores/auth_state.dart';

import '../test/support/vibe_mate_read_fixture.dart';

// Optional localhost proxy forwards only this production GET with the user's
// existing session. No credentials are stored in this test, its logs, or defines.
class _LiveVibeRead extends VibeMateReadFixture {
  final _http = HttpClient();
  Completer<void>? holdDelivery;
  Completer<Map<String, dynamic>>? responseReady;
  int liveReads = 0;
  Object? readError;

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    if (path != ApiEndpoints.programsVibeMateRecommend) {
      return super.get(
        path,
        queryParameters: queryParameters,
        authorized: authorized,
      );
    }
    const port = String.fromEnvironment('VIBE_READ_PORT');
    const nonce = String.fromEnvironment('VIBE_READ_NONCE');
    try {
      // Record contract violations without calling WidgetTester's guarded
      // expectations from the production widget's build/initState callback.
      if (!authorized ||
          queryParameters?['page'] != 0 ||
          queryParameters?['size'] != 8) {
        throw StateError('Unexpected recommendation request contract.');
      }
      final request = await _http.getUrl(
        Uri.parse('http://127.0.0.1:$port/$nonce'),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      if (response.statusCode != 200) {
        throw StateError(
          'Read-only proxy returned HTTP ${response.statusCode}.',
        );
      }
      final body =
          jsonDecode(await utf8.decodeStream(response)) as Map<String, dynamic>;
      liveReads++;
      responseReady?.complete(body);
      await holdDelivery?.future;
      return body;
    } catch (error) {
      readError = error;
      rethrow;
    }
  }

  void close() => _http.close(force: true);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> show(WidgetTester tester, VibeMateReadFixture api) async {
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          scrollBehavior: const AppScrollBehavior(),
          home: Scaffold(
            body: ExploreScreen(
              isActive: true,
              programService: ProgramService(client: api),
              tasteService: TasteService(client: api),
              guestTasteService: VibeMateGuestFixture(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    await tester.pumpAndSettle();
    await binding.takeScreenshot(name);
  }

  Future<void> waitForResponse(WidgetTester tester, _LiveVibeRead api) async {
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (!api.responseReady!.isCompleted) {
      if (api.readError != null) throw api.readError!;
      if (DateTime.now().isAfter(deadline)) {
        fail('The read-only recommendation request did not complete.');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  tearDown(AuthState.instance.clear);

  testWidgets(
    'native populated fixture, refresh retention, and logout hiding',
    (tester) async {
      AuthState.instance.replace(
        accessToken: 'UI-fixture',
        userId: 'UI-fixture',
      );
      final api = VibeMateReadFixture();
      await show(tester, api);
      await tester.ensureVisible(find.text('💘 취향이 비슷한 사용자의 스크랩'));
      await capture(tester, '01-vibe-mate-populated-fixture');
      expect(find.text('추천 프로그램 1'), findsOneWidget);
      api
        ..label = '갱신된 추천'
        ..pendingVibe = Completer<void>();
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('추천 프로그램 1'), findsOneWidget);
      expect(find.byType(HotProgramsSkeleton), findsNothing);
      await capture(tester, '02-vibe-mate-refresh-retains-fixture');
      api.pendingVibe!.complete();
      await refresh;
      await tester.pumpAndSettle();
      expect(find.text('갱신된 추천 1'), findsOneWidget);
      AuthState.instance.clear();
      await tester.pumpAndSettle();
      expect(find.byType(VibeMateSection), findsNothing);
      final reads = api.recommendationReads;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();
      expect(api.recommendationReads, reads);
      await capture(tester, '03-vibe-mate-hidden-guest');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'native empty reason remains visible after real pull-to-refresh',
    (tester) async {
      AuthState.instance.replace(
        accessToken: 'UI-fixture',
        userId: 'UI-fixture',
      );
      final api = VibeMateReadFixture()
        ..emptyReason = 'NOT_ENOUGH_TASTE_KEYWORDS';
      await show(tester, api);
      await tester.ensureVisible(find.text('아직 취향이 비슷한 사용자를 찾지 못했어요'));
      expect(find.text('아직 취향이 비슷한 사용자를 찾지 못했어요'), findsOneWidget);
      final scroll = find
          .descendant(
            of: find.byType(RefreshIndicator),
            matching: find.byType(Scrollable),
          )
          .first;
      final scrollable = tester.state<ScrollableState>(scroll);
      scrollable.position.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.drag(scroll, const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(api.recommendationReads, 2);
      await tester.ensureVisible(find.text('아직 취향이 비슷한 사용자를 찾지 못했어요'));
      await capture(tester, '04-vibe-mate-empty-keywords-fixture');
      expect(tester.takeException(), isNull);
    },
  );

  const liveEnabled = String.fromEnvironment('VIBE_READ_PORT') != '';
  testWidgets(
    'native production GET initial load and refresh retain actual response',
    (tester) async {
      // The auth marker controls UI visibility only. The host proxy uses the
      // already signed-in user's real token for precisely the documented GET.
      AuthState.instance.replace(
        accessToken: 'UI-read-only-proxy',
        userId: 'UI-read-only-proxy',
      );
      final api = _LiveVibeRead();
      addTearDown(api.close);
      api.responseReady = Completer<Map<String, dynamic>>();
      // Isolate the production section from other sections' network enrichers.
      // Full Explore placement and parent refresh are covered above and in widgets.
      await tester.pumpWidget(const SizedBox.shrink());
      final sectionKey = GlobalKey<VibeMateSectionState>();
      await tester.pumpWidget(
        ScreenUtilPlusInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: Scaffold(
              appBar: AppBar(title: const Text('탐색')),
              body: ListView(
                children: [
                  VibeMateSection(
                    key: sectionKey,
                    service: ProgramService(client: api),
                    isActive: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await waitForResponse(tester, api);
      final first =
          (await api.responseReady!.future)['data'] as Map<String, dynamic>;
      final section = find.byType(VibeMateSection);
      await tester.ensureVisible(section);
      await capture(tester, '05-vibe-mate-live-api');
      final before = tester
          .widgetList<Text>(
            find.descendant(of: section, matching: find.byType(Text)),
          )
          .map((text) => text.data)
          .toList();
      api.holdDelivery = Completer<void>();
      api.responseReady = Completer<Map<String, dynamic>>();
      final refresh = sectionKey.currentState!.prepareRefresh();
      await waitForResponse(tester, api);
      final next = await api.responseReady!.future;
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        tester
            .widgetList<Text>(
              find.descendant(of: section, matching: find.byType(Text)),
            )
            .map((text) => text.data)
            .toList(),
        before,
      );
      expect(
        find.descendant(
          of: section,
          matching: find.byType(HotProgramsSkeleton),
        ),
        findsNothing,
      );
      await capture(tester, '06-vibe-mate-live-api-during-refresh');
      api.holdDelivery!.complete();
      (await refresh)();
      await tester.pumpAndSettle();
      expect(api.liveReads, 2);
      // Only non-sensitive response metadata is printed.
      // ignore: avoid_print
      print(
        'VIBE_LIVE_READ status=200 count=${(first['content'] as List).length} '
        'emptyReason=${first['emptyReason']} refreshEmptyReason=${(next['data'] as Map)['emptyReason']}',
      );
      expect(tester.takeException(), isNull);
    },
    skip: !liveEnabled,
  );
}
