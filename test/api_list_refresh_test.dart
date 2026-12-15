import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/components/app_refresh_indicator.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/constants/app_scroll_behavior.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/screens/bookmark/bookmark_screen.dart';
import 'package:muntum/screens/bookmark/components/went_to_records_view.dart';
import 'package:muntum/screens/home/explore_screen.dart';
import 'package:muntum/screens/home/my_niche_screen.dart';
import 'package:muntum/screens/home/search_screen.dart';
import 'package:muntum/screens/home/see_more_screen.dart';
import 'package:muntum/screens/mypage/audience/report_list_screen.dart';
import 'package:muntum/screens/mypage/audience/went_to_screen.dart';
import 'package:muntum/screens/mypage/common/announcement_screen.dart';
import 'package:muntum/screens/mypage/curator/curator_application_history_screen.dart';
import 'package:muntum/screens/mypage/curator/written_program_list_page.dart';
import 'package:muntum/screens/mypage/manager/announcement_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/curation_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/curator_application_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/keyword_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/program_curations_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/program_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/program_report_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/user_manage_screen.dart';
import 'package:muntum/services/admin_curation_service.dart';
import 'package:muntum/services/admin_user_service.dart';
import 'package:muntum/services/announcement_service.dart';
import 'package:muntum/services/curation_service.dart';
import 'package:muntum/services/curator_application_service.dart';
import 'package:muntum/services/guest_taste_service.dart';
import 'package:muntum/services/keyword_service.dart';
import 'package:muntum/services/program_reaction_service.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/services/scrap_service.dart';
import 'package:muntum/services/suggestion_service.dart';
import 'package:muntum/services/taste_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/stores/program_scrap_store.dart';

/// Every service in this test uses a GET-only in-memory backend.
class _ReadFixture extends ApiClient {
  bool empty = false;
  String label = 'API 항목';
  Completer<void>? pending;
  Object? error;
  final reads = <String>[];

  Map<String, dynamic> get item => {
    'id': 'fixture',
    'userId': 'fixture',
    'curatorId': 'fixture',
    'name': label,
    'title': label,
    'programName': label,
    'nickname': label,
    'tagline': label,
    'submittedProgramTitle': label,
    'content': label,
    'role': 'AUDIENCE',
    'email': 'fixture@example.invalid',
    'programId': 'fixture',
    'venueName': '장소',
    'status': 'APPROVED',
    'statusInfo': {'status': 'PENDING'},
    'publicationStatus': 'PUBLISHED',
    'hasPublicCuration': true,
    'startDate': '2099-01-01',
    'endDate': '2099-12-31',
    'createdAt': '2026-12-01T00:00:00',
    'images': <String>[],
    'curator': {'curatorId': 'fixture', 'nickname': label},
    'applicant': {'userId': 'fixture', 'nickname': label, 'role': 'AUDIENCE'},
  };

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    reads.add(path);
    await pending?.future;
    if (error != null) throw error!;
    final detail =
        path == ApiEndpoints.myCuratorProfile ||
        path == '${ApiEndpoints.myCurations}/fixture' ||
        path == ApiEndpoints.managerCuration('fixture') ||
        path == ApiEndpoints.program('fixture');
    return {
      'status': 200,
      'data': detail
          ? item
          : {
              'content': empty ? <Object>[] : [item],
              'selectedKeywords': <Object>[],
              'number': 0,
              'size': 100,
              'totalElements': empty ? 0 : 1,
              'totalPages': 1,
              'last': true,
            },
    };
  }
}

class _GuestFixture extends GuestTasteService {
  @override
  Future<List<GuestTasteRecommendation>> load() async => [];
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStore.instance.saveTokens(
      accessToken: 'fixture',
      refreshToken: 'fixture',
      role: 'MANAGER',
      userId: 'fixture',
    );
    ProgramScrapStore.instance.clear(notify: false);
  });
  tearDown(() async {
    await TokenStore.instance.clear();
    ProgramScrapStore.instance.clear(notify: false);
  });

  final pages = <String, Widget Function(_ReadFixture)>{
    'keywords': (api) =>
        KeywordManageScreen(service: KeywordService(client: api)),
    'curation manager': (api) =>
        CurationManageScreen(service: AdminCurationService(client: api)),
    'application manager': (api) => CuratorApplicationManageScreen(
      service: CuratorApplicationService(client: api),
    ),
    'program manager': (api) => ProgramManageScreen(
      service: ProgramService(client: api),
      adminCurationService: AdminCurationService(client: api),
    ),
    'user manager': (api) =>
        UserManageScreen(service: AdminUserService(client: api)),
    'notice manager': (api) =>
        AnnouncementManageScreen(service: AnnouncementService(client: api)),
    'report manager': (api) =>
        ProgramReportManageScreen(service: SuggestionService(client: api)),
    'application history': (api) => CuratorApplicationHistoryScreen(
      service: CuratorApplicationService(client: api),
    ),
    'written posts': (api) => WrittenProgramList(
      service: CurationService(client: api),
      programService: ProgramService(client: api),
    ),
    'reaction programs': (api) =>
        WentToScreen(service: ProgramReactionService(client: api)),
    'visit records': (api) =>
        WentToRecordsView(service: ProgramReactionService(client: api)),
    'scraps': (api) => BookmarkScreen(scrapService: ScrapService(client: api)),
    'notices': (api) =>
        AnnouncementScreen(service: AnnouncementService(client: api)),
    'my reports': (api) =>
        ReportListScreen(service: SuggestionService(client: api)),
    'program posts': (api) => ProgramCurationsManageScreen(
      program: ProgramModel.fromJson({'id': 'fixture', 'title': '프로그램'}),
      curationService: CurationService(client: api),
      adminService: AdminCurationService(client: api),
    ),
    'collection': (api) => SeeMoreScreen(
      type: SeeMoreType.allPrograms,
      programService: ProgramService(client: api),
    ),
    'ending programs': (api) => SeeMoreScreen(
      type: SeeMoreType.endingThisMonth,
      programService: ProgramService(client: api),
    ),
    'taste list': (api) => SeeMoreScreen(
      type: SeeMoreType.myTaste,
      tasteService: TasteService(client: api),
      programService: ProgramService(client: api),
    ),
    'search': (api) =>
        SearchScreen(programService: ProgramService(client: api)),
    'explore': (api) => ExploreScreen(
      isActive: true,
      programService: ProgramService(client: api),
      guestTasteService: _GuestFixture(),
    ),
    'personalized explore': (api) => ExploreScreen(
      isActive: true,
      programService: ProgramService(client: api),
      guestTasteService: _GuestFixture(),
      tasteService: TasteService(client: api),
    ),
    'taste carousel': (api) => MyNicheScreen(
      isActive: true,
      programService: ProgramService(client: api),
      tasteService: TasteService(client: api),
      keywordService: KeywordService(client: api),
    ),
  };

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (_, _) => MaterialApp(
          theme: AppTheme.light,
          scrollBehavior: const AppScrollBehavior(),
          home: Scaffold(body: page),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'personalized explore publishes sections together after all reads',
    (tester) async {
      final programs = _ReadFixture();
      final taste = _ReadFixture();
      await pumpPage(
        tester,
        ExploreScreen(
          isActive: true,
          programService: ProgramService(client: programs),
          tasteService: TasteService(client: taste),
        ),
      );
      expect(find.text('API 항목'), findsWidgets);
      programs.pending = Completer<void>();
      taste.label = '갱신된 취향 카드';
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('갱신된 취향 카드'), findsNothing);
      expect(find.text('API 항목'), findsWidgets);
      programs.pending!.complete();
      await refresh;
      await tester.pumpAndSettle();
      expect(find.text('갱신된 취향 카드'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  for (final entry in pages.entries) {
    for (final empty in [false, true]) {
      testWidgets(
        '${entry.key}: ${empty ? 'empty' : 'short'} refresh preserves data and completes',
        (tester) async {
          final api = _ReadFixture()..empty = empty;
          if (entry.key == 'explore') AuthState.instance.clear();
          await pumpPage(tester, entry.value(api));
          if (entry.key == 'search') {
            await tester.enterText(find.byType(TextField).first, '검색');
            await tester.testTextInput.receiveAction(TextInputAction.search);
            await tester.pumpAndSettle();
          }
          expect(find.byType(AppRefreshIndicator), findsWidgets);
          final before = api.reads.length;
          final oldTextCount = find.text('API 항목').evaluate().length;
          if (!empty) expect(oldTextCount, greaterThan(0));
          api.pending = Completer<void>();
          final scroll = find
              .descendant(
                of: find.byType(AppRefreshIndicator).first,
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.drag(scroll, const Offset(0, 500));
          for (var frame = 0; frame < 12; frame++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(api.reads.length, greaterThan(before));
          expect(
            find.text('API 항목').evaluate().length,
            greaterThanOrEqualTo(oldTextCount),
          );
          expect(find.byType(ListLayoutSkeleton), findsNothing);
          final spinner = tester.widget<RefreshProgressIndicator>(
            find.byType(RefreshProgressIndicator).first,
          );
          expect(spinner.valueColor!.value, AppColors.gray900);
          expect(spinner.backgroundColor, AppColors.white);
          api.pending!.complete();
          await tester.pumpAndSettle();
          expect(find.byType(RefreshProgressIndicator), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
    testWidgets('${entry.key}: failed refresh keeps rows and permits retry', (
      tester,
    ) async {
      final api = _ReadFixture();
      if (entry.key == 'explore') AuthState.instance.clear();
      await pumpPage(tester, entry.value(api));
      if (entry.key == 'search') {
        await tester.enterText(find.byType(TextField).first, '검색');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
      }
      final oldTextCount = find.text('API 항목').evaluate().length;
      expect(oldTextCount, greaterThan(0));
      api.pending = Completer<void>();
      api.error = const ApiException(
        statusCode: 503,
        message: 'fixture read failure',
      );
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator).first)
          .onRefresh();
      await tester.pump();
      api.pending!.complete();
      await refresh;
      await tester.pumpAndSettle();
      expect(
        find.text('API 항목').evaluate().length,
        greaterThanOrEqualTo(oldTextCount),
      );
      expect(find.byType(ListLayoutSkeleton), findsNothing);
      final beforeRetry = api.reads.length;
      api.error = null;
      api.pending = null;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator).first)
          .onRefresh();
      await tester.pumpAndSettle();
      expect(api.reads.length, greaterThan(beforeRetry));
      expect(find.text('API 항목'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
