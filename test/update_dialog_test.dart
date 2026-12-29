import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/update_dialog.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/services/update_service.dart';

void main() {
  for (final required in [true, false]) {
    testWidgets(
      'update dialog dismissal and store action (required=$required)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var opens = 0;
        await tester.pumpWidget(
          ScreenUtilPlusInit(
            designSize: const Size(390, 844),
            builder: (_, _) =>
                MaterialApp(theme: AppTheme.light, home: const Scaffold()),
          ),
        );
        showAppUpdateDialog(
          context: tester.element(find.byType(Scaffold)),
          updateInfo: AppUpdateInfo(
            isRequired: required,
            title: '원격 제목',
            message: '원격 본문',
            storeUrl: Uri.parse('https://apps.apple.com/app/id6789416280'),
            installedVersion: AppReleaseVersion.parse('1.1.5', build: 16),
            latestVersion: AppReleaseVersion.parse('1.2.0', build: 31),
          ),
          onUpdate: () async {
            opens++;
          },
        );
        await tester.pumpAndSettle();
        if (required) {
          expect(find.text('업데이트가 필요해요'), findsOneWidget);
          expect(find.text('문틈을 계속 이용하려면\n최신 버전으로 업데이트해 주세요.'), findsOneWidget);
          expect(find.text('나중에'), findsNothing);
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
          expect(find.byType(Dialog), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(Dialog), findsOneWidget);
        } else {
          expect(find.text('원격 제목'), findsOneWidget);
          expect(find.text('원격 본문'), findsOneWidget);
          expect(find.text('나중에'), findsOneWidget);
        }
        await tester.tap(find.text(required ? '업데이트' : '지금 업데이트'));
        await tester.pumpAndSettle();
        expect(opens, 1);
        expect(find.byType(Dialog), required ? findsOneWidget : findsNothing);
      },
    );
  }
}
