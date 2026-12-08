import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/cards/horizontal.dart';
import 'package:muntum/components/cards/vertical_card.dart';
import 'package:muntum/components/program_ended_overlay.dart';
import 'package:muntum/components/program_ended_badge.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/models/program_model.dart';

void main() {
  Future<void> pumpCard(WidgetTester tester, Widget card) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(home: Scaffold(body: card)),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final ended in [true, false]) {
    for (final showEndedState in [true, false]) {
      testWidgets('scrap card ended=$ended styling=$showEndedState', (
        tester,
      ) async {
        final program = ProgramModel.fromJson({
          'id': 'scrap-test', 'title': '보관함 프로그램', 'venueName': '전시장',
          'ended': ended,
          // Only the server's ended flag determines the visual state.
          'startDate': ended ? '2099-01-01' : '2020-01-01',
          'endDate': ended ? '2099-12-31' : '2020-12-31',
        })..hasCurator = true;
        await pumpCard(
          tester,
          VerticalCard(
            program: program,
            entrySource: 'scrap',
            showEndedState: showEndedState,
          ),
        );
        final faded = ended && showEndedState;
        final badge = find.byType(ProgramEndedBadge);
        expect(badge, faded ? findsOneWidget : findsNothing);
        if (faded) {
          final image = tester.getRect(find.byType(ClipRRect).first);
          final badgeRect = tester.getRect(badge);
          expect(badgeRect.left, closeTo(image.left + 8, .01));
          expect(badgeRect.top, closeTo(image.top + 10, .01));
          expect(image.contains(badgeRect.bottomRight), isTrue);
        }
        expect(
          find.byType(ProgramEndedOverlay),
          faded ? findsOneWidget : findsNothing,
        );
        expect(
          tester.widget<Text>(find.text(program.title)).style!.color,
          faded ? AppColors.gray800 : AppColors.gray900,
        );
        for (final text in [program.locationName, program.cardDateText]) {
          expect(
            tester.widget<Text>(find.text(text)).style!.color,
            faded ? AppColors.gray500 : AppColors.gray700,
          );
        }
        expect(
          find.byKey(const ValueKey('program-curator-badge')),
          findsOneWidget,
        );
        final titleTap = find
            .ancestor(
              of: find.text(program.title),
              matching: find.byType(GestureDetector),
            )
            .first;
        expect(tester.widget<GestureDetector>(titleTap).onTap, isNotNull);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('shared 30 percent white overlay preserves existing card taps', (
    tester,
  ) async {
    var taps = 0;
    await pumpCard(
      tester,
      HorizontalCard(
        program: ProgramModel.fromJson({
          'id': 'ended',
          'title': '종료 카드',
          'ended': true,
        }),
        onTap: () => taps++,
      ),
    );
    final overlay = find.byType(ProgramEndedOverlay);
    final tint = tester.widget<ColoredBox>(
      find.descendant(of: overlay, matching: find.byType(ColoredBox)),
    );
    expect(tint.color, AppColors.white.withValues(alpha: .3));
    final ignore = tester.widget<IgnorePointer>(
      find.descendant(of: overlay, matching: find.byType(IgnorePointer)),
    );
    expect(ignore.ignoring, isTrue);
    await tester.tapAt(tester.getCenter(overlay));
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });
}
