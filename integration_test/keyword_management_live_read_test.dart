import 'dart:convert';
import 'dart:io';

import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_config.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/screens/mypage/manager/components/keyword_edit_sheet.dart';
import 'package:muntum/screens/mypage/manager/components/keyword_manage_card.dart';
import 'package:muntum/screens/mypage/manager/keyword_manage_screen.dart';
import 'package:muntum/services/keyword_service.dart';
import 'package:muntum/stores/auth_state.dart';

/// Allows only production keyword GETs, including during automatic auth retry.
/// The existing session stays in memory; credentials are never embedded in APKs.
class _ReadOnlyKeywordHttpClient implements HttpClient {
  _ReadOnlyKeywordHttpClient(this.accessToken);

  final String accessToken;
  final _client = HttpClient();
  final requests = <String>[];
  final blockedRequests = <String>[];

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    if (method != 'GET' ||
        url.origin != ApiConfig.baseUrl ||
        !RegExp(
          r'^/api/v1/keywords(?:/[^/]+(?:/programs)?)?$',
        ).hasMatch(url.path)) {
      blockedRequests.add('$method ${url.path}');
      throw StateError('Live verification permits keyword GET requests only.');
    }
    requests.add('$method ${url.path}');
    final request = await _client.openUrl(method, url);
    request.followRedirects = false;
    request.headers.set('Authorization', 'Bearer $accessToken');
    return request;
  }

  @override
  void close({bool force = false}) => _client.close(force: force);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('KEYWORD_LIVE_READ');
  const bridgePort = int.fromEnvironment('KEYWORD_LIVE_BRIDGE_PORT');
  const bridgePath = String.fromEnvironment('KEYWORD_LIVE_BRIDGE_PATH');

  testWidgets(
    'Android real API list, pagination, search and detail are read-only',
    (tester) async {
      // A loopback-only, temporary host bridge reuses an existing valid session.
      // adb reverse connects the isolated test emulator without writing tokens.
      final bridgeClient = HttpClient();
      final bridgeRequest = await bridgeClient.getUrl(
        Uri.http('127.0.0.1:$bridgePort', '/$bridgePath'),
      );
      final bridgeResponse = await bridgeRequest.close();
      expect(bridgeResponse.statusCode, 200);
      final session =
          jsonDecode(await utf8.decodeStream(bridgeResponse)) as Map;
      bridgeClient.close(force: true);
      expect(session['role'], 'MANAGER');
      final client = _ReadOnlyKeywordHttpClient(
        session['accessToken'] as String,
      );
      addTearDown(() {
        client.close(force: true);
        AuthState.instance.clear();
      });
      final service = KeywordService(client: ApiClient(httpClient: client));

      final firstPage = await service.fetchManagementKeywords(size: 10);
      expect(firstPage.content, isNotEmpty);
      final all = await service.fetchAllManagementKeywords();
      expect(all.length, firstPage.totalElements);
      expect(all.map((item) => item.id).toSet().length, all.length);
      expect(all.every((item) => item.name.trim().isNotEmpty), isTrue);
      if (firstPage.hasMore) {
        final secondPage = await service.fetchManagementKeywords(
          page: 1,
          size: 10,
        );
        expect(secondPage.page, 1);
        expect(secondPage.content, isNotEmpty);
        expect(
          firstPage.content
              .map((item) => item.id)
              .toSet()
              .intersection(secondPage.content.map((item) => item.id).toSet()),
          isEmpty,
        );
      }
      final detail = await service.fetchManagementKeyword(all.first.id);
      expect(detail.id, all.first.id);
      expect(detail.name, all.first.name);
      AuthState.instance.replace(
        accessToken: session['accessToken'] as String,
        role: session['role'] as String,
      );
      await tester.pumpWidget(
        ScreenUtilPlusInit(
          designSize: const Size(390, 844),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (_, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: KeywordManageScreen(service: service),
          ),
        ),
      );
      Future<void> waitFor(bool Function() condition) async {
        final deadline = DateTime.now().add(const Duration(seconds: 30));
        while (!condition()) {
          if (DateTime.now().isAfter(deadline)) fail('Live UI timed out.');
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpAndSettle();
      }

      await waitFor(() => find.text('${all.length}개').evaluate().isNotEmpty);
      expect(find.text(all.first.name), findsOneWidget);
      await binding.convertFlutterSurfaceToImage();
      await tester.pump();
      await binding.takeScreenshot('10-live-api-list');
      await tester.tap(find.byTooltip('키워드 검색'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), all.first.name);
      await tester.pumpAndSettle();
      final matching = all.where((item) => item.name.contains(all.first.name));
      expect(find.text('${matching.length}개'), findsOneWidget);
      expect(find.byType(KeywordManageCard), findsNWidgets(matching.length));
      await binding.takeScreenshot('11-live-api-search');
      tester.widget<AppBarWidget>(find.byType(AppBarWidget)).onLeadingTap!();
      await tester.pumpAndSettle();
      final readsBeforeEdit = client.requests.length;
      await tester.tap(find.byTooltip('${all.first.name} 수정'));
      await waitFor(() {
        final deleteIcon = find.byWidgetPredicate(
          (widget) =>
              widget is IconButton &&
              widget.tooltip == '키워드 삭제' &&
              widget.onPressed != null,
        );
        return client.requests.length > readsBeforeEdit &&
            deleteIcon.evaluate().isNotEmpty;
      });
      expect(find.byType(KeywordEditSheet), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        detail.name,
      );
      await binding.takeScreenshot('12-live-api-detail');
      // Cancel only: no add/save/delete interaction is permitted in a live test.
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(find.byType(KeywordEditSheet), findsNothing);
      expect(client.blockedRequests, isEmpty);
      expect(
        client.requests.every((request) => request.startsWith('GET ')),
        isTrue,
      );
      expect(tester.takeException(), isNull);
      // Only public keyword names/counts are reported, never credentials or claims.
      // ignore: avoid_print
      print(
        'LIVE_READ_OK count=${all.length} GETs=${client.requests.length} '
        'blocked=${client.blockedRequests.length} sample=${all.first.name}',
      );
    },
    skip: !enabled,
  );
}
