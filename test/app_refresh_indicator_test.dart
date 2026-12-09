import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/app_refresh_indicator.dart';
import 'package:muntum/constants/app_scroll_behavior.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/constants/colors.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final count in [0, 1, 30]) {
      testWidgets(
        '$platform refreshes $count rows with shared styling and retention',
        (tester) async {
          final pending = Completer<void>();
          var calls = 0;
          final controller = ScrollController();
          addTearDown(controller.dispose);
          Future<void> refresh() {
            calls++;
            return pending.future;
          }

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light.copyWith(platform: platform),
              scrollBehavior: const AppScrollBehavior(),
              home: Scaffold(
                body: count == 0
                    ? AppRefreshIndicator.placeholder(
                        onRefresh: refresh,
                        child: const Center(child: Text('빈 목록')),
                      )
                    : AppRefreshIndicator(
                        onRefresh: refresh,
                        child: ListView(
                          controller: controller,
                          children: List.generate(
                            count,
                            (index) =>
                                SizedBox(height: 60, child: Text('항목 $index')),
                          ),
                        ),
                      ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, 400),
          );
          for (var frame = 0; frame < 10; frame++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(calls, 1);
          expect(find.text(count == 0 ? '빈 목록' : '항목 0'), findsOneWidget);
          final spinner = tester.widget<RefreshProgressIndicator>(
            find.byType(RefreshProgressIndicator),
          );
          expect(spinner.valueColor!.value, AppColors.gray900);
          expect(spinner.backgroundColor, AppColors.white);
          pending.complete();
          await tester.pumpAndSettle();
          expect(find.byType(RefreshProgressIndicator), findsNothing);
        },
      );
    }
  }

  testWidgets(
    'concurrent requests share one future and failure permits retry',
    (tester) async {
      var calls = 0;
      var pending = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppRefreshIndicator.placeholder(
              onRefresh: () {
                calls++;
                return pending.future;
              },
              child: const Center(child: Text('보존할 내용')),
            ),
          ),
        ),
      );
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh;
      final first = refresh();
      final second = refresh();
      expect(identical(first, second), isTrue);
      expect(calls, 1);
      pending.completeError(StateError('fixture failure'));
      await first;
      await tester.pumpAndSettle();
      expect(find.text('보존할 내용'), findsOneWidget);
      expect(find.text('새로고침하지 못했어요. 잠시 후 다시 시도해주세요.'), findsOneWidget);
      pending = Completer<void>();
      final retry = refresh();
      expect(calls, 2);
      pending.complete();
      await retry;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
