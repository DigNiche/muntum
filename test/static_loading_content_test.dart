import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/screens/home/my_niche_screen.dart';
import 'package:muntum/screens/home/components/searchbar.dart';
import 'package:muntum/screens/map/map_screen.dart';
import 'package:muntum/screens/mypage/common/profile_screen.dart';
import 'package:muntum/screens/mypage/common/terms_detail_screen.dart';
import 'package:muntum/screens/mypage/common/withdraw_screen.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    AuthState.instance.clear();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });
  tearDown(AuthState.instance.clear);

  Future<void> show(
    WidgetTester tester,
    Widget content, {
    bool screen = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) =>
            MaterialApp(home: screen ? content : Scaffold(body: content)),
      ),
    );
  }

  testWidgets('application field labels are visible while their values load', (
    tester,
  ) async {
    await show(tester, const ApplicationDetailSkeleton());
    for (final label in ['프로그램명', '한줄소개', '소개글']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byType(SkeletonBlock), findsWidgets);
  });

  testWidgets('review card field labels stay visible while values load', (
    tester,
  ) async {
    await show(
      tester,
      const ListItemLayoutSkeleton(type: SkeletonListType.review),
    );
    for (final label in ['프로그램명', '장소', '큐레이터']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byType(SkeletonBlock), findsWidgets);
  });

  testWidgets(
    'curation section titles, labels and search action are not skeletons',
    (tester) async {
      await show(tester, const CurationReviewSkeleton());
      for (final label in [
        '프로그램 정보',
        '작성 내용',
        '프로그램명',
        '장소',
        '한줄소개',
        '소개글',
        '프로그램 검색',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.byType(SkeletonBlock), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'terms reading actions are visible while API titles and consent states load',
    (tester) async {
      await show(tester, const TermsSettingsSkeleton());
      expect(find.text('약관 내용 보기'), findsNWidgets(2));
      expect(find.byType(SkeletonBlock), findsWidgets);
    },
  );

  testWidgets(
    'map search and fixed filters appear before location and map initialization',
    (tester) async {
      await show(tester, const MapScreen(isActive: false));
      expect(find.byType(SearchBarWidget), findsOneWidget);
      for (final label in [
        '🔥지금핫한',
        '무료',
        '이번주',
        '예약없이',
        '전시',
        '공연',
        '체험',
        '축제',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.byType(MapLayoutSkeleton), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('map back action is usable before map initialization', (
    tester,
  ) async {
    var wentBack = false;
    await show(
      tester,
      MapScreen(isActive: false, onBack: () => wentBack = true),
    );
    final back = find
        .descendant(
          of: find.byType(MapScreen),
          matching: find.byType(GestureDetector),
        )
        .first;
    await tester.tap(back);
    expect(wentBack, true);
  });

  testWidgets(
    'known terms content renders immediately without a document skeleton',
    (tester) async {
      await show(
        tester,
        const TermsDetailScreen(title: '서비스 이용약관', content: '이미 전달받은 약관 본문'),
        screen: true,
      );
      expect(find.byType(DocumentSkeleton), findsNothing);
      expect(find.byType(MarkdownBody), findsOneWidget);
      expect(
        tester.widget<MarkdownBody>(find.byType(MarkdownBody)).data,
        '이미 전달받은 약관 본문',
      );
    },
  );

  testWidgets('bundled privacy content has no API loading skeleton', (
    tester,
  ) async {
    await show(
      tester,
      const TermsDetailScreen(title: '개인정보 처리방침', termType: 'PRIVACY_POLICY'),
      screen: true,
    );
    expect(find.byType(DocumentSkeleton), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownBody), findsOneWidget);
  });

  testWidgets('local sign-in check does not hide fixed profile menus', (
    tester,
  ) async {
    AuthState.instance.replace(accessToken: 'test', nickname: '테스트');
    await show(tester, const ProfileScreen());
    for (final label in [
      '내 취향 키워드',
      '내 정보 수정',
      '제보하기',
      '공지사항',
      '이용약관',
      '버전정보',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('테스트'), findsOneWidget);
  });

  testWidgets(
    'guest taste prompt is visible without a fake carousel skeleton',
    (tester) async {
      await show(tester, const MyNicheScreen(isActive: false));
      expect(find.byType(TasteCarouselSkeleton), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(TasteCarouselSkeleton), findsNothing);
    },
  );

  testWidgets(
    'local withdrawal-provider lookup does not skeletonize static content',
    (tester) async {
      await show(tester, const WithdrawScreen(), screen: true);
      expect(find.text('회원 탈퇴'), findsOneWidget);
      expect(find.byType(SkeletonBlock), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(SkeletonBlock), findsNothing);
    },
  );
}
