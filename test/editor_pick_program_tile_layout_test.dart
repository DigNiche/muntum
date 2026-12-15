import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_program_tile.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('SUIT');
    for (final weight in ['Medium', 'SemiBold']) {
      font.addFont(rootBundle.load('assets/fonts/SUIT-$weight.ttf'));
    }
    await font.load();
  });

  for (final width in [320.0, 390.0, 430.0]) {
    for (final textScale in [1.0, 1.5]) {
      for (final title in ['프로그램명', '겸재 정선 – 조선의 눈으로\n조선을 그리다']) {
        testWidgets('remove icon aligns with first title line: '
            '$width / $textScale / $title', (tester) async {
          tester.view.physicalSize = Size(width, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          var removals = 0;
          await tester.pumpWidget(
            ScreenUtilPlusInit(
              designSize: const Size(390, 844),
              builder: (_, _) => MaterialApp(
                theme: AppTheme.light,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(textScale)),
                  child: child!,
                ),
                home: Scaffold(
                  body: Padding(
                    padding: EdgeInsets.all(36.w),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: EditorPickProgramTile(
                        program: ProgramModel.fromJson({
                          'id': 'layout-fixture',
                          'title': title,
                          'venueName': '대구간송미술관',
                          'startDate': '2026-09-16',
                          'endDate': '2026-12-27',
                        }),
                        onRemove: () => removals++,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final text = tester.widget<Text>(find.text(title));
          final titleRect = tester.getRect(find.text(title));
          final firstLineHeight =
              text.style!.fontSize! * text.style!.height! * textScale;
          final iconRect = tester.getRect(find.byIcon(Icons.close));
          expect(
            iconRect.center.dy,
            closeTo(titleRect.top + firstLineHeight / 2, .1),
          );
          expect(iconRect.left, greaterThanOrEqualTo(titleRect.right));
          expect(
            iconRect.right,
            closeTo(
              tester.getRect(find.byType(EditorPickProgramTile)).right,
              .1,
            ),
          );
          final target = find.byTooltip('프로그램 삭제: $title');
          expect(tester.getSize(target).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(target).height, greaterThanOrEqualTo(48));
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(removals, 1);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
