import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/screens/mypage/common/withdraw_screen.dart';
import 'package:muntum/screens/onboarding/initial_screen.dart';
import 'package:muntum/services/kakao_auth_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/stores/program_scrap_store.dart';
import 'package:muntum/stores/user_preference_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'support/withdrawal_fixtures.dart';

const disclosure =
    '계정 정보는 삭제되며 복구할 수 없습니다.\n'
    '일부 활동 기록은 익명 처리되어 보관됩니다.';

void main() {
  late TestWithdrawalUser user;
  late TestWithdrawalApple apple;
  late TestWithdrawalKakao kakao;
  late TestWithdrawalStorage storage;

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
    storage = TestWithdrawalStorage(FlutterSecureStoragePlatform.instance);
    FlutterSecureStoragePlatform.instance = storage;
    await TokenStore.instance.saveTokens(
      accessToken: 'muntum-access',
      refreshToken: 'muntum-refresh',
      authProvider: 'EMAIL',
    );
    user = TestWithdrawalUser();
    apple = TestWithdrawalApple(user);
    kakao = TestWithdrawalKakao();
    ProgramScrapStore.instance.setScrapped(
      ProgramModel.fromJson({'id': 'saved'}),
      true,
      notify: false,
    );
    UserPreferenceStore.instance.updateKeywords(['취향']);
  });

  tearDown(() async {
    FlutterSecureStoragePlatform.instance = storage.delegate;
    await TokenStore.instance.clear();
    ProgramScrapStore.instance.clear(notify: false);
    UserPreferenceStore.instance.clear();
  });

  Future<void> show(
    WidgetTester tester,
    String provider, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async => tester.pumpWidget(const SizedBox.shrink()));
    final screen = switch (provider) {
      'EMAIL' => WithdrawPasswordScreen(userService: user),
      'APPLE' => WithdrawAppleScreen(appleAuthService: apple),
      _ => WithdrawKakaoScreen(kakaoAuthService: kakao, userService: user),
    };
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => RepaintBoundary(
          key: const ValueKey('withdraw-flow-preview'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: screen,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (provider == 'EMAIL') {
      await tester.enterText(find.byType(TextField), 'correct-password');
      await tester.pump();
    }
  }

  Future<void> openConfirmation(WidgetTester tester, String provider) async {
    await tester.tap(
      find.text(switch (provider) {
        'EMAIL' => '확인',
        'APPLE' => 'Apple로 본인인증',
        _ => '카카오로 본인인증',
      }),
    );
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester, String provider) async {
    await openConfirmation(tester, provider);
    await tester.tap(find.text('탈퇴하기'));
    await tester.pumpAndSettle();
  }

  void expectSignedOut() {
    expect(AuthState.instance.isLoggedIn, false);
    expect(TokenStore.instance.accessToken, isNull);
    expect(ProgramScrapStore.instance.scrappedPrograms, isEmpty);
    expect(UserPreferenceStore.instance.selectedKeywords, isEmpty);
  }

  for (final provider in ['EMAIL', 'APPLE', 'KAKAO']) {
    group(provider, () {
      testWidgets(
        'confirmation explains deletion and anonymized retention; cancel does not submit',
        (tester) async {
          await show(tester, provider);
          await openConfirmation(tester, provider);
          expect(user.requests, isEmpty);
          expect(find.text(disclosure), findsOneWidget);
          expect(tester.widget<Text>(find.text(disclosure)).maxLines, isNull);
          expect(find.textContaining('모든 활동 정보가 삭제'), findsNothing);
          await tester.tap(find.text('취소'));
          await tester.pumpAndSettle();
          expect(user.requests, isEmpty);
          expect(AuthState.instance.isLoggedIn, true);
          expect(
            await TokenStore.instance.readRefreshToken(),
            'muntum-refresh',
          );
        },
      );

      testWidgets(
        'success sends provider-only proof and clears all state after response',
        (tester) async {
          user.ready = Completer<void>();
          await show(tester, provider);
          // There is intentionally no saved email or email-login API in this fixture.
          expect(await TokenStore.instance.readEmail(), isNull);
          await confirm(tester, provider);
          expect(user.requests.single, switch (provider) {
            'EMAIL' => {'password': 'correct-password'},
            'APPLE' => {
              'token': 'apple-token-1',
              'authorizationCode': 'apple-code-1',
              'nonce': 'apple-nonce-1',
            },
            _ => {'token': 'kakao-token-1'},
          });
          expect(AuthState.instance.isLoggedIn, true);
          expect(
            await TokenStore.instance.readRefreshToken(),
            'muntum-refresh',
          );
          expect(
            tester.widget<ButtonSolid>(find.byType(ButtonSolid).first).onTap,
            isNull,
          );
          user.ready!.complete();
          await tester.pumpAndSettle();
          expect(find.byType(WithdrawCompleteScreen), findsOneWidget);
          expectSignedOut();
          expect(await TokenStore.instance.readRefreshToken(), isNull);
        },
      );

      for (final code in ['A006', 'A008', 'A002', 'WITHDRAWN_TOKEN']) {
        testWidgets(
          '$code clears the session and returns to login, not completion',
          (tester) async {
            user.failure = ApiException(
              code: code,
              statusCode: code == 'A002' ? 404 : 401,
              message: '인증 오류',
            );
            await show(tester, provider);
            await confirm(tester, provider);
            expect(find.byType(InitialScreen), findsOneWidget);
            expect(find.byType(WithdrawCompleteScreen), findsNothing);
            expectSignedOut();
            expect(await TokenStore.instance.readRefreshToken(), isNull);
            expect(user.requests, hasLength(1));
          },
        );
      }

      testWidgets('expired JWT without a refresh token returns to login', (
        tester,
      ) async {
        await storage.delete(key: 'refreshToken', options: {});
        user.failure = const ApiException(
          code: 'A007',
          statusCode: 401,
          message: '만료',
        );
        await show(tester, provider);
        await confirm(tester, provider);
        expect(find.byType(InitialScreen), findsOneWidget);
        expectSignedOut();
        expect(user.requests, hasLength(1));
      });

      testWidgets(
        'temporary refresh failure with a readable refresh token does not log out',
        (tester) async {
          user.failure = const ApiException(
            code: 'A007',
            statusCode: 401,
            message: '만료',
          );
          await show(tester, provider);
          await confirm(tester, provider);
          expect(find.byType(InitialScreen), findsNothing);
          expect(AuthState.instance.isLoggedIn, true);
          expect(
            await TokenStore.instance.readRefreshToken(),
            'muntum-refresh',
          );
          expect(user.requests, hasLength(1));
        },
      );

      for (final failure in [
        const ApiException(code: 'E001', statusCode: 500, message: '서버 오류'),
        const ApiException(
          code: 'G004',
          statusCode: 503,
          message: '잠시 후 다시 시도해주세요.',
        ),
        const SocketException('response lost'),
      ]) {
        testWidgets(
          '${failure is ApiException ? failure.code : failure.runtimeType} failure is not a password mismatch, logout or automatic retry',
          (tester) async {
            user.failure = failure;
            await show(tester, provider);
            await confirm(tester, provider);
            expect(find.byType(WithdrawCompleteScreen), findsNothing);
            expect(find.byType(InitialScreen), findsNothing);
            expect(find.text('비밀번호가 일치하지 않아요'), findsNothing);
            expect(AuthState.instance.isLoggedIn, true);
            expect(
              await TokenStore.instance.readRefreshToken(),
              'muntum-refresh',
            );
            await tester.pump(const Duration(seconds: 5));
            expect(user.requests, hasLength(1));
          },
        );
      }

      testWidgets(
        'device cleanup failure after success keeps completion and never replays server deletion',
        (tester) async {
          storage.failDelete = true;
          await show(tester, provider);
          await confirm(tester, provider);
          expectSignedOut();
          final complete = tester.widget<WithdrawCompleteScreen>(
            find.byType(WithdrawCompleteScreen),
          );
          expect(complete.cleanupPending, true);
          expect(find.textContaining('회원탈퇴는 완료됐지만'), findsOneWidget);
          expect(await TokenStore.instance.readRefreshToken(), isNull);
          expect(storage.readCalls, 0);
          final preferences = await SharedPreferences.getInstance();
          expect(preferences.getBool('sessionCleared'), true);
          expect(preferences.getString('authProvider'), isNull);
          expect(user.requests, hasLength(1));
          await tester.tap(find.text('완료'));
          await tester.pumpAndSettle();
          expect(find.byType(InitialScreen), findsOneWidget);
          expect(user.requests, hasLength(1));
          expect(storage.deleteCalls, 2);
        },
      );

      testWidgets('cleanup stays locked until storage finishes', (
        tester,
      ) async {
        storage.deleteReady = Completer<void>();
        await show(tester, provider);
        await confirm(tester, provider);
        expectSignedOut();
        expect(find.byType(WithdrawCompleteScreen), findsNothing);
        expect(
          tester.widget<ButtonSolid>(find.byType(ButtonSolid).first).onTap,
          isNull,
        );
        storage.deleteReady!.complete();
        await tester.pumpAndSettle();
        expect(find.byType(WithdrawCompleteScreen), findsOneWidget);
        expect(user.requests, hasLength(1));
      });

      testWidgets(
        'success still clears account state if the screen was closed while request was pending',
        (tester) async {
          user.ready = Completer<void>();
          await show(tester, provider);
          await confirm(tester, provider);
          await tester.pumpWidget(const SizedBox.shrink());
          user.ready!.complete();
          await tester.pumpAndSettle();
          expectSignedOut();
          expect(tester.takeException(), isNull);
        },
      );

      for (final code
          in provider == 'EMAIL'
              ? <String>[]
              : [
                  'A016',
                  'A021',
                  if (provider == 'APPLE') 'A019',
                  provider == 'APPLE' ? 'A020' : 'A031',
                ]) {
        testWidgets(
          '$code retry obtains another authorization rather than reusing a consumed token/code',
          (tester) async {
            user.failure = ApiException(
              code: code,
              statusCode: 400,
              message: '인증 확인 실패',
            );
            await show(tester, provider);
            await confirm(tester, provider);
            expect(AuthState.instance.isLoggedIn, true);
            await tester.pump(const Duration(seconds: 3));
            user.failure = null;
            await confirm(tester, provider);
            expect(user.requests, hasLength(2));
            expect(user.requests.first['token'], endsWith('-1'));
            expect(user.requests.last['token'], endsWith('-2'));
            if (provider == 'APPLE') {
              expect(user.requests.last['authorizationCode'], 'apple-code-2');
              expect(user.requests.last['nonce'], 'apple-nonce-2');
            }
            expect(find.byType(WithdrawCompleteScreen), findsOneWidget);
          },
        );
      }

      testWidgets('confirmation fits narrow screens with enlarged text', (
        tester,
      ) async {
        await show(
          tester,
          provider,
          size: const Size(320, 568),
          textScale: 1.3,
        );
        await openConfirmation(tester, provider);
        expect(tester.takeException(), isNull);
        expect(find.text(disclosure), findsOneWidget);
        if (Platform.environment['MUNTUM_UI_CAPTURE'] == '1' &&
            provider == 'EMAIL') {
          await tester.runAsync(() async {
            final boundary = tester.renderObject<RenderRepaintBoundary>(
              find.byKey(const ValueKey('withdraw-flow-preview')),
            );
            final image = await boundary.toImage(pixelRatio: 2);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File(
              '/tmp/muntum-withdrawal-disclosure.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.tap(find.text('취소'));
        await tester.pumpAndSettle();
      });
    });
  }

  testWidgets(
    'only withdrawal POST A003 marks the password field and editing permits a corrected retry',
    (tester) async {
      user.failure = const ApiException(
        code: 'A003',
        statusCode: 401,
        message: '비밀번호가 일치하지 않습니다',
      );
      await show(tester, 'EMAIL');
      await confirm(tester, 'EMAIL');
      expect(find.text('비밀번호가 일치하지 않아요'), findsOneWidget);
      expect(AuthState.instance.isLoggedIn, true);
      await tester.enterText(find.byType(TextField), 'corrected-password');
      await tester.pump();
      expect(find.text('비밀번호가 일치하지 않아요'), findsNothing);
      user.failure = null;
      await confirm(tester, 'EMAIL');
      expect(user.requests.last, {'password': 'corrected-password'});
      expect(find.byType(WithdrawCompleteScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Apple SDK cancel never submits withdrawal or displays a failure',
    (tester) async {
      apple.failure = const SignInWithAppleAuthorizationException(
        code: AuthorizationErrorCode.canceled,
        message: 'cancelled',
      );
      await show(tester, 'APPLE');
      await openConfirmation(tester, 'APPLE');
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(user.requests, isEmpty);
      expect(AuthState.instance.isLoggedIn, true);
    },
  );

  testWidgets(
    'Kakao SDK cancel never submits withdrawal or displays a failure',
    (tester) async {
      kakao.failure = const KakaoLoginCanceledException();
      await show(tester, 'KAKAO');
      await openConfirmation(tester, 'KAKAO');
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(user.requests, isEmpty);
    },
  );
}
