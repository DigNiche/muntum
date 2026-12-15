import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/components/app_refresh_indicator.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/constants/app_scroll_behavior.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/models/admin_curation_model.dart';
import 'package:muntum/models/curation_model.dart';
import 'package:muntum/screens/mypage/manager/curation_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/keyword_manage_screen.dart';
import 'package:muntum/services/admin_curation_service.dart';
import 'package:muntum/stores/auth_state.dart';
import '../test/support/keyword_management_fake.dart';

class _CurationFixture extends AdminCurationService {
  _CurationFixture(this.empty);
  final bool empty;
  Completer<void>? pending;
  int reads = 0;
  @override
  Future<PageResponse<AdminCurationModel>> fetchList({
    required CurationStatus status,
    int page = 0,
    int size = 20,
  }) async {
    reads++;
    await pending?.future;
    return PageResponse.fromList(
      empty || status != CurationStatus.pending
          ? []
          : [
              AdminCurationModel.fromJson({
                'id': 'fixture',
                'tagline': '보존할 큐레이션',
                'content': '모의 목록',
                'submittedProgramTitle': '보존할 큐레이션',
                'images': <String>[],
                'status': 'PENDING',
                'curator': {'nickname': '모의 큐레이터'},
              }),
            ],
    );
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final page in ['keywords', 'curations']) {
    for (final empty in [false, true]) {
      testWidgets('Android $page ${empty ? 'empty' : 'short'} refresh', (
        tester,
      ) async {
        AuthState.instance.replace(
          accessToken: 'in-memory-refresh-fixture',
          role: 'MANAGER',
        );
        addTearDown(() => AuthState.instance.clear());
        final keywords = FakeKeywordManagementService(count: empty ? 0 : 1);
        final curations = _CurationFixture(empty);
        await tester.pumpWidget(
          ScreenUtilPlusInit(
            designSize: const Size(390, 844),
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (_, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              scrollBehavior: const AppScrollBehavior(),
              home: page == 'keywords'
                  ? KeywordManageScreen(service: keywords)
                  : CurationManageScreen(service: curations),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final before = page == 'keywords'
            ? keywords.listCalls
            : curations.reads;
        keywords.pendingList = Completer();
        curations.pending = Completer();
        final scroll = find
            .descendant(
              of: find.byType(AppRefreshIndicator),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.drag(scroll, const Offset(0, 500));
        for (var frame = 0; frame < 12; frame++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(
          page == 'keywords' ? keywords.listCalls : curations.reads,
          greaterThan(before),
        );
        expect(find.byType(ListLayoutSkeleton), findsNothing);
        if (!empty) {
          expect(
            find.text(page == 'keywords' ? '가만히 못 있는 편' : '보존할 큐레이션'),
            findsOneWidget,
          );
        }
        final spinner = tester.widget<RefreshProgressIndicator>(
          find.byType(RefreshProgressIndicator),
        );
        expect(spinner.valueColor!.value, AppColors.gray900);
        expect(spinner.backgroundColor, AppColors.white);
        await binding.convertFlutterSurfaceToImage();
        await tester.pump();
        await binding.takeScreenshot(
          'refresh-$page-${empty ? 'empty' : 'short'}',
        );
        keywords.pendingList!.complete(keywords.keywords);
        curations.pending!.complete();
        await tester.pumpAndSettle();
        expect(find.byType(RefreshProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
