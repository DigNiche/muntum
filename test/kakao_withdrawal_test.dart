import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/models/auth_models.dart';
import 'package:muntum/screens/mypage/common/withdraw_screen.dart';
import 'package:muntum/services/kakao_auth_service.dart';
import 'package:muntum/services/user_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/stores/user_preference_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Kakao extends KakaoAuthService {
  int calls = 0;
  Exception? failure;
  Completer<void>? ready;

  @override
  Future<SocialLoginRequest> authorize() =>
      throw StateError('Withdrawal must require reauthentication.');

  @override
  Future<SocialLoginRequest> authorizeForWithdrawal() async {
    calls++;
    await ready?.future;
    if (failure != null) throw failure!;
    return SocialLoginRequest(
      provider: SocialAuthProvider.kakao,
      token: 'new-kakao-token-$calls',
    );
  }
}

class _User extends UserService {
  final tokens = <String>[];
  Exception? failure;
  Completer<void>? ready;

  @override
  Future<void> withdrawWithKakao({required String token}) async {
    tokens.add(token);
    await ready?.future;
    if (failure != null) throw failure!;
  }
}

class _Api extends ApiClient {
  final calls = <Map<String, Object?>>[];

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async {
    calls.add({'path': path, 'body': body, 'authorized': authorized});
    return {'message': '회원탈퇴가 완료되었습니다.'};
  }
}

void main() {
  setUpAll(() async {
    final font = FontLoader('SUIT');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/SUIT-$weight.ttf'));
    }
    await font.load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'authProvider': 'KAKAO'});
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStore.instance.saveTokens(
      accessToken: 'muntum-test-token',
      refreshToken: 'muntum-test-refresh',
      authProvider: 'KAKAO',
    );
    UserPreferenceStore.instance.updateKeywords(['보존할 키워드']);
  });

  tearDown(() async {
    await TokenStore.instance.clear();
    UserPreferenceStore.instance.clear();
  });

  Future<void> show(
    WidgetTester tester, {
    _Kakao? kakao,
    _User? user,
    Widget? screen,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => RepaintBoundary(
          key: const ValueKey('kakao-withdraw-preview'),
          child: MaterialApp(
            theme: AppTheme.light,
            debugShowCheckedModeBanner: false,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home:
                screen ??
                WithdrawKakaoScreen(
                  kakaoAuthService: kakao ?? _Kakao(),
                  userService: user ?? _User(),
                ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.text('카카오로 본인인증'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('탈퇴하기'));
    await tester.pumpAndSettle();
  }

  test(
    'Kakao withdrawal sends only token in the body and uses MUNTUM authorization',
    () async {
      final api = _Api();
      await UserService(
        client: api,
      ).withdrawWithKakao(token: 'fresh-kakao-token');
      expect(api.calls, [
        {
          'path': '/api/v1/users/me',
          'body': {'token': 'fresh-kakao-token'},
          'authorized': true,
        },
      ]);
    },
  );

  testWidgets(
    'stored Kakao provider opens Kakao verification instead of a password field',
    (tester) async {
      await show(tester, screen: const WithdrawScreen());
      expect(find.byType(WithdrawKakaoScreen), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('카카오로 본인인증'), findsOneWidget);
    },
  );

  for (final provider in ['APPLE', 'EMAIL']) {
    testWidgets('$provider keeps its existing withdrawal screen', (
      tester,
    ) async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString('authProvider', provider);
      await show(tester, screen: const WithdrawScreen());
      expect(
        find.byType(
          provider == 'APPLE' ? WithdrawAppleScreen : WithdrawPasswordScreen,
        ),
        findsOneWidget,
      );
      expect(find.byType(WithdrawKakaoScreen), findsNothing);
    });
  }

  testWidgets(
    'reauthentication alone cannot delete; final cancellation keeps the session',
    (tester) async {
      final kakao = _Kakao();
      final user = _User();
      await show(tester, kakao: kakao, user: user);
      await tester.tap(find.text('카카오로 본인인증'));
      await tester.pumpAndSettle();
      expect(kakao.calls, 1);
      expect(user.tokens, isEmpty);
      expect(find.text('정말 탈퇴하시겠습니까?'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(user.tokens, isEmpty);
      expect(AuthState.instance.isLoggedIn, true);
      expect(
        UserPreferenceStore.instance.selectedKeywords,
        contains('보존할 키워드'),
      );
    },
  );

  testWidgets('SDK cancellation is quiet and does not send withdrawal', (
    tester,
  ) async {
    final kakao = _Kakao()..failure = const KakaoLoginCanceledException();
    final user = _User();
    await show(tester, kakao: kakao, user: user);
    await tester.tap(find.text('카카오로 본인인증'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(user.tokens, isEmpty);
    expect(AuthState.instance.isLoggedIn, true);
  });

  testWidgets(
    'successful confirmed withdrawal clears credentials and opens completion',
    (tester) async {
      final user = _User()..ready = Completer<void>();
      await show(tester, user: user);
      await confirm(tester);
      expect(user.tokens, ['new-kakao-token-1']);
      expect(AuthState.instance.isLoggedIn, true);
      expect(
        await TokenStore.instance.readRefreshToken(),
        'muntum-test-refresh',
      );
      final action = tester.widget<ButtonSolid>(find.byType(ButtonSolid).first);
      expect(action.onTap, isNull);
      user.ready!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(WithdrawCompleteScreen), findsOneWidget);
      expect(AuthState.instance.isLoggedIn, false);
      expect(TokenStore.instance.accessToken, isNull);
      expect(await TokenStore.instance.readRefreshToken(), isNull);
      expect(UserPreferenceStore.instance.selectedKeywords, isEmpty);
    },
  );

  testWidgets(
    'server failure preserves the session; a retry requires a newly authenticated token',
    (tester) async {
      final kakao = _Kakao();
      final user = _User()
        ..failure = const ApiException(
          statusCode: 502,
          code: 'A031',
          message: '카카오 인증 연결 해제에 실패했습니다',
        );
      await show(tester, kakao: kakao, user: user);
      await confirm(tester);
      expect(find.byType(WithdrawCompleteScreen), findsNothing);
      expect(AuthState.instance.isLoggedIn, true);
      expect(
        await TokenStore.instance.readRefreshToken(),
        'muntum-test-refresh',
      );
      user.failure = null;
      await tester.pump(const Duration(seconds: 3));
      await confirm(tester);
      expect(kakao.calls, 2);
      expect(user.tokens, ['new-kakao-token-1', 'new-kakao-token-2']);
      expect(find.byType(WithdrawCompleteScreen), findsOneWidget);
    },
  );

  testWidgets('repeated taps cannot start overlapping reauthentication', (
    tester,
  ) async {
    final kakao = _Kakao()..ready = Completer<void>();
    final user = _User();
    await show(tester, kakao: kakao, user: user);
    await tester.tap(find.text('카카오로 본인인증'));
    await tester.pump();
    await tester.tap(find.text('카카오로 확인 중...'));
    expect(kakao.calls, 1);
    kakao.ready!.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(user.tokens, isEmpty);
  });

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(1024, 768),
  ]) {
    testWidgets('Kakao verification fits $size with larger text', (
      tester,
    ) async {
      await show(tester, size: size, textScale: 1.3);
      expect(find.text('카카오로 본인인증'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'captures the real Kakao withdrawal widget without deleting an account',
    (tester) async {
      await show(tester);
      expect(find.text('안전한 탈퇴를 위해\n본인확인이 필요해요.'), findsOneWidget);
      if (Platform.environment['MUNTUM_UI_CAPTURE'] != '1') return;
      await tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('kakao-withdraw-preview')),
        );
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '/tmp/muntum-kakao-withdraw.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    },
  );
}
