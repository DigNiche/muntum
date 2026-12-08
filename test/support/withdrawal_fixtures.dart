import 'dart:async';

import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:muntum/models/auth_models.dart';
import 'package:muntum/services/apple_auth_service.dart';
import 'package:muntum/services/kakao_auth_service.dart';
import 'package:muntum/services/user_service.dart';

class TestWithdrawalUser extends UserService {
  final requests = <Map<String, String>>[];
  Object? failure;
  Completer<void>? ready;

  Future<void> _respond(Map<String, String> body) async {
    requests.add(body);
    await ready?.future;
    if (failure != null) throw failure!;
  }

  @override
  Future<void> withdraw({required String password}) =>
      _respond({'password': password});

  @override
  Future<void> withdrawWithApple({
    required String token,
    required String authorizationCode,
    required String nonce,
  }) => _respond({
    'token': token,
    'authorizationCode': authorizationCode,
    'nonce': nonce,
  });

  @override
  Future<void> withdrawWithKakao({required String token}) =>
      _respond({'token': token});
}

class TestWithdrawalApple extends AppleAuthService {
  TestWithdrawalApple(TestWithdrawalUser user) : super(userService: user);
  int authorizations = 0;
  Exception? failure;

  @override
  Future<SocialLoginRequest> authorize() async {
    authorizations++;
    if (failure != null) throw failure!;
    return SocialLoginRequest(
      provider: SocialAuthProvider.apple,
      token: 'apple-token-$authorizations',
      authorizationCode: 'apple-code-$authorizations',
      nonce: 'apple-nonce-$authorizations',
    );
  }
}

class TestWithdrawalKakao extends KakaoAuthService {
  int authorizations = 0;
  Exception? failure;

  @override
  Future<SocialLoginRequest> authorizeForWithdrawal() async {
    authorizations++;
    if (failure != null) throw failure!;
    return SocialLoginRequest(
      provider: SocialAuthProvider.kakao,
      token: 'kakao-token-$authorizations',
    );
  }
}

/// Delegates real test storage except for injected read/delete failures.
class TestWithdrawalStorage extends FlutterSecureStoragePlatform {
  TestWithdrawalStorage(this.delegate);
  final FlutterSecureStoragePlatform delegate;
  bool failDelete = false;
  int deleteCalls = 0;
  int readCalls = 0;
  Completer<void>? deleteReady;

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async {
    deleteCalls++;
    await deleteReady?.future;
    if (failDelete) throw StateError('simulated device storage failure');
    await delegate.delete(key: key, options: options);
  }

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) {
    readCalls++;
    return delegate.read(key: key, options: options);
  }

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) => delegate.write(key: key, value: value, options: options);

  @override
  Future<bool> containsKey({
    required String key,
    required Map<String, String> options,
  }) => delegate.containsKey(key: key, options: options);

  @override
  Future<Map<String, String>> readAll({required Map<String, String> options}) =>
      delegate.readAll(options: options);

  @override
  Future<void> deleteAll({required Map<String, String> options}) =>
      delegate.deleteAll(options: options);
}
