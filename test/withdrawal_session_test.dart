import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/services/withdrawal_session.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/stores/program_scrap_store.dart';
import 'package:muntum/stores/user_preference_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/withdrawal_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestWithdrawalStorage storage;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    storage = TestWithdrawalStorage(FlutterSecureStoragePlatform.instance);
    FlutterSecureStoragePlatform.instance = storage;
    await TokenStore.instance.saveTokens(
      accessToken: 'access',
      refreshToken: 'refresh',
      userId: 'user',
      email: 'user@example.test',
      nickname: '사용자',
      role: 'AUDIENCE',
      authProvider: 'EMAIL',
    );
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

  test(
    'memory and caches clear before the device storage Future completes',
    () async {
      storage.deleteReady = Completer<void>();
      final clearing = WithdrawalSession.clear();
      expect(TokenStore.instance.accessToken, isNull);
      expect(AuthState.instance.isLoggedIn, false);
      expect(ProgramScrapStore.instance.scrappedPrograms, isEmpty);
      expect(UserPreferenceStore.instance.selectedKeywords, isEmpty);
      storage.deleteReady!.complete();
      expect(await clearing, true);
    },
  );

  test(
    'cleanup attempts profile removal even when Keychain deletion fails',
    () async {
      storage.failDelete = true;
      expect(await WithdrawalSession.clear(), false);
      final prefs = await SharedPreferences.getInstance();
      for (final key in [
        'refreshToken',
        'userId',
        'email',
        'nickname',
        'role',
        'authProvider',
      ]) {
        expect(prefs.containsKey(key), false, reason: key);
      }
      expect(prefs.getBool('sessionCleared'), true);
      expect(AuthState.instance.isLoggedIn, false);
    },
  );

  test(
    'a durable cleared-session marker blocks a leftover secure token before reading Keychain',
    () async {
      SharedPreferences.setMockInitialValues({'sessionCleared': true});
      expect(await TokenStore.instance.readRefreshToken(), isNull);
      expect(storage.readCalls, 0);
    },
  );

  test(
    'only a successful explicit sign-in enables the replacement refresh token',
    () async {
      storage.failDelete = true;
      expect(await WithdrawalSession.clear(), false);
      expect(await TokenStore.instance.readRefreshToken(), isNull);
      await TokenStore.instance.saveTokens(
        accessToken: 'replacement-access',
        refreshToken: 'replacement-refresh',
      );
      expect(
        await TokenStore.instance.readRefreshToken(),
        'replacement-refresh',
      );
      expect(AuthState.instance.accessToken, 'replacement-access');
      expect(
        (await SharedPreferences.getInstance()).getBool('sessionCleared'),
        isNot(true),
      );
    },
  );

  test(
    'a successful cleanup can be retried independently without calling withdrawal',
    () async {
      storage.failDelete = true;
      expect(await WithdrawalSession.clear(), false);
      storage.failDelete = false;
      expect(await WithdrawalSession.clear(), true);
      expect(storage.deleteCalls, 2);
      expect(await TokenStore.instance.readRefreshToken(), isNull);
    },
  );

  test('only A003 classifies as a password mismatch', () {
    expect(
      WithdrawalFailure.fromException(
        const ApiException(code: 'A003', message: 'wrong'),
      ).action,
      WithdrawalFailureAction.password,
    );
    for (final code in [
      '007',
      'A016',
      'A021',
      'A019',
      'A020',
      'A025',
      'A031',
      'E001',
      'G004',
    ]) {
      expect(
        WithdrawalFailure.fromException(
          ApiException(code: code, message: 'retry'),
        ).action,
        WithdrawalFailureAction.retry,
        reason: code,
      );
    }
  });

  test(
    'temporary JWT refresh failure keeps a readable refresh token, absent token requires sign-in',
    () async {
      const expired = ApiException(code: 'A007', message: 'expired');
      expect(
        (await WithdrawalFailure.resolve(expired)).action,
        WithdrawalFailureAction.retry,
      );
      expect(AuthState.instance.isLoggedIn, true);
      await storage.delete(key: 'refreshToken', options: {});
      expect(
        (await WithdrawalFailure.resolve(expired)).action,
        WithdrawalFailureAction.signIn,
      );
    },
  );
}
