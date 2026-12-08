import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/components/cards/vertical_card.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/models/program_reaction.dart';
import 'package:muntum/screens/bookmark/bookmark_screen.dart';
import 'package:muntum/services/program_reaction_service.dart';
import 'package:muntum/services/scrap_service.dart';
import 'package:muntum/stores/program_scrap_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('SUIT');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/SUIT-$weight.ttf'));
    }
    await font.load();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStore.instance.clear();
    ProgramScrapStore.instance.clear(notify: false);
    await TokenStore.instance.saveTokens(
      accessToken: 'test-access',
      refreshToken: 'test-refresh',
      role: 'AUDIENCE',
    );
  });
  tearDown(() async {
    ProgramScrapStore.instance.clear(notify: false);
    await TokenStore.instance.clear();
  });

  Future<void> pumpBookmarks(
    WidgetTester tester,
    _Scraps scraps,
    _Records records,
    Size size,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          home: Scaffold(
            body: BookmarkScreen(
              scrapService: scraps,
              reactionService: records,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(834, 1194),
  ]) {
    testWidgets(
      'scrap loading and loaded posters occupy the same rectangle at $size',
      (tester) async {
        final scraps = _Scraps();
        await pumpBookmarks(tester, scraps, _Records(), size);
        expect(find.byType(BookmarkGridSkeleton), findsOneWidget);
        expect(find.byType(ProgramListSkeleton), findsNothing);
        final loading = tester.getRect(
          find.byKey(const ValueKey('bookmark-skeleton-poster-0')),
        );
        scraps.response.complete(PageResponse.fromList([_program]));
        await tester.pumpAndSettle();
        final poster = find
            .descendant(
              of: find.byType(VerticalCard),
              matching: find.byType(ClipRRect),
            )
            .first;
        final loaded = tester.getRect(poster);
        expect(loaded.left, closeTo(loading.left, .01));
        expect(loaded.top, closeTo(loading.top, 1));
        expect(loaded.size.width, closeTo(loading.width, .01));
        expect(loaded.size.height, closeTo(loading.height, .01));
        expect(find.byType(BookmarkGridSkeleton), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'visit tab loads its own timeline while scraps are still pending',
    (tester) async {
      final scraps = _Scraps();
      final records = _Records();
      await pumpBookmarks(tester, scraps, records, const Size(390, 844));
      await tester.tap(find.text('다녀온 기록'));
      await tester.pumpAndSettle();
      expect(find.byType(VisitRecordSkeleton), findsWidgets);
      final loadingImage = tester.getRect(
        find.byKey(const ValueKey('visit-skeleton-poster')).first,
      );
      final loadingBody = tester.getRect(
        find.byKey(const ValueKey('visit-skeleton-body')).first,
      );
      records.response.complete(PageResponse.fromList([_program]));
      await tester.pumpAndSettle();
      expect(find.byType(VisitRecordSkeleton), findsNothing);
      final image = tester.getRect(
        find.byKey(const ValueKey('visit-program-image-record')),
      );
      final body = tester.getRect(
        find.byKey(const ValueKey('visit-record-body-record')),
      );
      expect(image.topLeft, loadingImage.topLeft);
      expect(image.size, loadingImage.size);
      expect(body.topLeft, loadingBody.topLeft);
      expect(body.width, loadingBody.width);
      scraps.response.complete(PageResponse.fromList([]));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}

final _program = ProgramModel.fromJson({
  'id': 'record',
  'title': '프로그램',
  'venueName': '장소',
});

class _Scraps extends ScrapService {
  final response = Completer<PageResponse<ProgramModel>>();
  @override
  Future<PageResponse<ProgramModel>> fetchMyScraps({
    int page = 0,
    int size = 20,
    bool syncStore = true,
  }) => response.future;
}

class _Records extends ProgramReactionService {
  final response = Completer<PageResponse<ProgramModel>>();
  @override
  Future<PageResponse<ProgramModel>> fetchMyPrograms({
    required ProgramReaction reaction,
    int page = 0,
    int size = 20,
  }) => reaction == ProgramReaction.like
      ? response.future
      : Future.value(PageResponse.fromList([]));
  @override
  Future<ProgramReactionSummary> fetchMyRecord(String programId) async =>
      const ProgramReactionSummary(
        myReaction: ProgramReaction.like,
        myComment: '다녀온 기록입니다.',
      );
}
