import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_config.dart';
import 'package:muntum/components/app_refresh_indicator.dart';
import 'package:muntum/components/cards/horizontal.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/constants/app_scroll_behavior.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/screens/home/see_more_screen.dart';
import 'package:muntum/screens/mypage/common/announcement_screen.dart';
import 'package:muntum/screens/mypage/manager/announcement_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/curation_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/keyword_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/user_manage_screen.dart';
import 'package:muntum/services/admin_curation_service.dart';
import 'package:muntum/services/admin_user_service.dart';
import 'package:muntum/services/announcement_service.dart';
import 'package:muntum/services/keyword_service.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/stores/auth_state.dart';

class _ReadLedger {
  final responses = <int>[];
  final paths = <String>[];
  final blocked = <String>[];
  int skippedOptionalDetails = 0;
  Completer<void>? holdResponse;
}

/// Also guards clients created internally by image and metadata helpers.
class _GetOnlyOverrides extends HttpOverrides {
  _GetOnlyOverrides(this.ledger);
  final _ReadLedger ledger;
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _GetOnlyClient(super.createHttpClient(context), ledger);
}

class _GetOnlyClient implements HttpClient {
  _GetOnlyClient(this.delegate, this.ledger);
  final HttpClient delegate;
  final _ReadLedger ledger;
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) {
    if (method != 'GET') {
      ledger.blocked.add('$method ${url.path}');
      throw StateError('All live-test HTTP clients are GET-only.');
    }
    // List rendering may request optional period metadata. Avoid detail GETs
    // whose server-side view-count behavior is outside this read-only check.
    if (url.origin == ApiConfig.baseUrl &&
        !_ReadOnlyClient.paths.contains(url.path) &&
        !RegExp(r'^/api/v1/programs/[^/]+/curations$').hasMatch(url.path)) {
      throw StateError('Only list GETs are permitted.');
    }
    return delegate.openUrl(method, url);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);
  @override
  bool get autoUncompress => delegate.autoUncompress;
  @override
  set autoUncompress(bool value) => delegate.autoUncompress = value;
  @override
  void close({bool force = false}) => delegate.close(force: force);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Blocks all API mutations, including any automatic token refresh attempt.
class _ReadOnlyClient implements HttpClient {
  _ReadOnlyClient(this.delegate, this.token, this.ledger);
  final HttpClient delegate;
  final String token;
  final _ReadLedger ledger;
  static const paths = {
    '/api/v1/keywords',
    '/api/v1/announcements/manager',
    '/api/v1/announcements',
    '/api/v1/manager/curations',
    '/api/v1/admin/users',
    '/api/v1/programs/hot-keywords',
  };

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    if (method == 'GET' &&
        url.origin == ApiConfig.baseUrl &&
        RegExp(r'^/api/v1/programs/[^/]+$').hasMatch(url.path) &&
        !paths.contains(url.path)) {
      ledger.skippedOptionalDetails++;
      throw StateError(
        'Optional program detail GET disabled to avoid view-count writes.',
      );
    }
    if (url.origin != ApiConfig.baseUrl ||
        method != 'GET' ||
        !(paths.contains(url.path) ||
            RegExp(r'^/api/v1/programs/[^/]+/curations$').hasMatch(url.path))) {
      ledger.blocked.add('$method ${url.path}');
      throw StateError('Live refresh permits only allowlisted list GETs.');
    }
    ledger.paths.add(url.path);
    final request = await delegate.openUrl(method, url);
    request.followRedirects = false;
    if (token.isNotEmpty) {
      request.headers.set('Authorization', 'Bearer $token');
    }
    return _HeldResponseRequest(request, ledger);
  }

  @override
  void close({bool force = false}) => delegate.close(force: force);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The server responds before the test holds delivery to the production client.
class _HeldResponseRequest implements HttpClientRequest {
  _HeldResponseRequest(this.delegate, this.ledger);
  final HttpClientRequest delegate;
  final _ReadLedger ledger;
  @override
  HttpHeaders get headers => delegate.headers;
  @override
  Future<HttpClientResponse> close() async {
    final response = await delegate.close();
    ledger.responses.add(response.statusCode);
    await ledger.holdResponse?.future;
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('REFRESH_LIVE_READ');
  const publicOnly = bool.fromEnvironment('REFRESH_LIVE_PUBLIC_ONLY');
  const port = int.fromEnvironment('REFRESH_LIVE_BRIDGE_PORT');
  const path = String.fromEnvironment('REFRESH_LIVE_BRIDGE_PATH');
  final pages = <String, Widget Function(ApiClient)>{
    if (!publicOnly)
      'keywords': (client) =>
          KeywordManageScreen(service: KeywordService(client: client)),
    'notices': (client) => publicOnly
        ? AnnouncementScreen(service: AnnouncementService(client: client))
        : AnnouncementManageScreen(
            service: AnnouncementService(client: client),
          ),
    if (!publicOnly)
      'curations': (client) =>
          CurationManageScreen(service: AdminCurationService(client: client)),
    if (!publicOnly)
      'users': (client) =>
          UserManageScreen(service: AdminUserService(client: client)),
    'programs': (client) => SeeMoreScreen(
      type: SeeMoreType.allPrograms,
      initialFilter: Filter.exhibition,
      programService: ProgramService(client: client),
    ),
  };

  for (final page in pages.entries) {
    testWidgets('live GET refresh preserves ${page.key} list until delivery', (
      tester,
    ) async {
      final transport = HttpClient();
      String accessToken = '';
      if (!publicOnly) {
        final bridgeRequest = await transport.getUrl(
          Uri.http('127.0.0.1:$port', '/$path'),
        );
        final bridgeResponse = await bridgeRequest.close();
        expect(bridgeResponse.statusCode, 200);
        final session =
            jsonDecode(await utf8.decodeStream(bridgeResponse)) as Map;
        expect(session['role'], 'MANAGER');
        accessToken = session['accessToken'] as String;
      }
      final ledger = _ReadLedger();
      final previousOverrides = HttpOverrides.current;
      HttpOverrides.global = _GetOnlyOverrides(ledger);
      addTearDown(() => HttpOverrides.global = previousOverrides);
      final readOnly = _ReadOnlyClient(transport, accessToken, ledger);
      final client = ApiClient(httpClient: readOnly);
      if (publicOnly) {
        AuthState.instance.clear();
      } else {
        AuthState.instance.replace(accessToken: accessToken, role: 'MANAGER');
      }
      addTearDown(() {
        readOnly.close(force: true);
        AuthState.instance.clear();
      });
      await tester.pumpWidget(
        ScreenUtilPlusInit(
          designSize: const Size(390, 844),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (_, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            scrollBehavior: const AppScrollBehavior(),
            home: page.value(client),
          ),
        ),
      );
      Future<void> waitFor(bool Function() condition) async {
        final deadline = DateTime.now().add(const Duration(seconds: 30));
        while (!condition()) {
          if (DateTime.now().isAfter(deadline)) {
            fail('Live refresh state timed out.');
          }
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await waitFor(
        () =>
            find.byType(AppRefreshIndicator).evaluate().isNotEmpty &&
            ledger.responses.isNotEmpty &&
            find.byType(ListLayoutSkeleton).evaluate().isEmpty &&
            find.byType(ProgramListSkeleton).evaluate().isEmpty &&
            (page.key != 'programs' ||
                find.byType(HorizontalCard).evaluate().isNotEmpty),
      );
      await tester.pumpAndSettle();
      List<String> visibleText() => find
          .byType(Text)
          .evaluate()
          .map((element) => (element.widget as Text).data)
          .whereType<String>()
          .toList();
      final before = visibleText();
      final cardsBefore = find.byType(HorizontalCard).evaluate().length;
      final readsBefore = ledger.responses.length;
      final listState = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(AppRefreshIndicator).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final pixels = listState.position.pixels;
      ledger.holdResponse = Completer<void>();
      addTearDown(() {
        if (!ledger.holdResponse!.isCompleted) ledger.holdResponse!.complete();
      });
      final scroll = find
          .descendant(
            of: find.byType(AppRefreshIndicator).first,
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.drag(scroll, const Offset(0, 450));
      await waitFor(() => ledger.responses.length > readsBefore);
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(ledger.holdResponse!.isCompleted, isFalse);
      expect(visibleText(), before);
      expect(listState.position.pixels, closeTo(pixels, 0.1));
      expect(find.byType(ListLayoutSkeleton), findsNothing);
      expect(find.byType(ProgramListSkeleton), findsNothing);
      expect(find.byType(HorizontalCard).evaluate().length, cardsBefore);
      final spinner = tester.widget<RefreshProgressIndicator>(
        find.byType(RefreshProgressIndicator).first,
      );
      expect(spinner.valueColor!.value, AppColors.gray900);
      expect(spinner.backgroundColor, AppColors.white);
      if (publicOnly || page.key == 'keywords' || page.key == 'curations') {
        if (Platform.isAndroid) await binding.convertFlutterSurfaceToImage();
        await tester.pump();
        await binding.takeScreenshot('live-refresh-${page.key}-pending');
      }
      ledger.holdResponse!.complete();
      await waitFor(
        () => find.byType(RefreshProgressIndicator).evaluate().isEmpty,
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppRefreshIndicator), findsWidgets);
      expect(
        ledger.responses.every((status) => status >= 200 && status < 300),
        isTrue,
      );
      expect(ledger.blocked, isEmpty);
      expect(tester.takeException(), isNull);
      // Counts only: user names, email addresses and credentials are not logged.
      // ignore: avoid_print
      print(
        'LIVE_REFRESH_OK page=${page.key} GETs=${ledger.responses.length} retained=true blocked=${ledger.blocked.length} skippedOptionalDetails=${ledger.skippedOptionalDetails}',
      );
    }, skip: !enabled);
  }
}
