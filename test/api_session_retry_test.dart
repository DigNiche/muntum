import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_endpoints.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/models/keyword_type.dart';
import 'package:muntum/models/keyword_model.dart';
import 'package:muntum/services/keyword_service.dart';
import 'package:muntum/services/user_service.dart';
import 'package:muntum/services/apple_auth_service.dart';
import 'package:sign_in_with_apple_platform_interface/sign_in_with_apple_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStore.instance.saveTokens(
      accessToken: 'old-access',
      refreshToken: 'old-refresh',
    );
  });

  test(
    'keyword creation preserves the raw response message in ApiException',
    () async {
      const message = '유효하지 않은 키워드 타입입니다';
      final transport = _Transport(
        (_) async => _Response(400, {
          'status': 400,
          'error': 'K003',
          'message': message,
        }),
      );
      final service = KeywordService(client: ApiClient(httpClient: transport));

      await expectLater(
        service.createManagementKeyword('테스트키워드', type: KeywordType.theme),
        throwsA(
          isA<ApiException>()
              .having((error) => error.message, 'message', message)
              .having((error) => error.code, 'code', 'K003')
              .having((error) => error.statusCode, 'statusCode', 400),
        ),
      );
      expect(transport.requests, hasLength(1));
      expect(transport.requests.single.uri.path, ApiEndpoints.registerKeyword);
    },
  );

  for (final type in KeywordType.values) {
    test(
      'keyword POST serializes ${type.apiValue} and parses HTTP 201 through ApiClient',
      () async {
        final transport = _Transport((request) async {
          final body =
              jsonDecode(utf8.decode(request.bytes)) as Map<String, dynamic>;
          expect(body, {'name': '선택한 키워드', 'type': type.apiValue});
          expect(request.headers.values['Authorization'], 'Bearer old-access');
          expect(
            request.headers.values['Content-Type'],
            'application/json; charset=utf-8',
          );
          return _Response(201, {
            'message': '새로운 키워드가 등록되었습니다.',
            'data': {'id': 'fixture-id', ...body, 'categories': ''},
          });
        });
        final keyword = await KeywordService(
          client: ApiClient(httpClient: transport),
        ).createManagementKeyword('  선택한 키워드  ', type: type);
        expect(keyword.name, '선택한 키워드');
        expect(keyword.type, type.apiValue);
        expect(transport.requests.single.method, 'POST');
        expect(
          transport.requests.single.uri.path,
          ApiEndpoints.registerKeyword,
        );
      },
    );
  }

  test(
    'keyword PUT serializes the new type and preserves description and categories',
    () async {
      final transport = _Transport((request) async {
        final body =
            jsonDecode(utf8.decode(request.bytes)) as Map<String, dynamic>;
        expect(body, {
          'name': '수정한 이름',
          'type': '상황',
          'description': '유지할 설명',
          'categories': '교육, 몰입/감상',
        });
        return _Response(200, {
          'message': '키워드가 수정되었습니다.',
          'data': {'id': 'fixture-id', ...body},
        });
      });
      final keyword =
          await KeywordService(
            client: ApiClient(httpClient: transport),
          ).renameManagementKeyword(
            const KeywordModel(
              id: 'fixture-id',
              name: '기존 이름',
              type: '테마',
              description: '유지할 설명',
              category: '교육, 몰입/감상',
            ),
            '수정한 이름',
            type: KeywordType.situation,
          );
      expect(keyword.type, '상황');
      expect(transport.requests.single.method, 'PUT');
      expect(transport.requests.single.uri.path, '/api/v1/keywords/fixture-id');
    },
  );

  test(
    'all withdrawal methods send only their documented proof using MUNTUM bearer, and accept message-only 200',
    () async {
      final transport = _Transport(
        (_) async => _Response(200, {'message': '회원탈퇴가 완료되었습니다.'}),
      );
      final service = UserService(client: ApiClient(httpClient: transport));
      await service.withdraw(password: 'current-password');
      await service.withdrawWithApple(
        token: 'apple-identity',
        authorizationCode: 'one-use-code',
        nonce: 'nonce-claim',
      );
      await service.withdrawWithKakao(token: 'kakao-access');
      final bodies = [
        {'password': 'current-password'},
        {
          'token': 'apple-identity',
          'authorizationCode': 'one-use-code',
          'nonce': 'nonce-claim',
        },
        {'token': 'kakao-access'},
      ];
      expect(transport.requests, hasLength(3));
      for (var index = 0; index < bodies.length; index++) {
        final request = transport.requests[index];
        expect(request.method, 'POST');
        expect(request.uri.path, '/api/v1/users/me');
        expect(request.headers.values['Authorization'], 'Bearer old-access');
        expect(jsonDecode(utf8.decode(request.bytes)), bodies[index]);
      }
    },
  );

  test(
    'Apple SDK issues distinct code/nonce pairs for separate withdrawals and keeps each request paired',
    () async {
      final original = SignInWithApplePlatform.instance;
      final platform = _WithdrawalApplePlatform();
      SignInWithApplePlatform.instance = platform;
      addTearDown(() => SignInWithApplePlatform.instance = original);
      final transport = _Transport(
        (_) async => _Response(200, {'message': '회원탈퇴가 완료되었습니다.'}),
      );
      final service = AppleAuthService(
        userService: UserService(client: ApiClient(httpClient: transport)),
      );
      await service.withdraw();
      await service.withdraw();
      expect(platform.nonces[0], isNot(platform.nonces[1]));
      for (var index = 0; index < 2; index++) {
        expect(jsonDecode(utf8.decode(transport.requests[index].bytes)), {
          'token': 'apple-identity-${index + 1}',
          'authorizationCode': 'apple-code-${index + 1}',
          'nonce': platform.nonces[index],
        });
      }
    },
  );

  test(
    'expired withdrawal JWT refreshes and replays the same body only once',
    () async {
      final transport = _Transport((request) async {
        if (request.uri.path == ApiEndpoints.refresh) {
          return _Response(200, _rotated);
        }
        return request.headers.values['Authorization'] == 'Bearer new-access'
            ? _Response(200, {'message': '회원탈퇴가 완료되었습니다.'})
            : _Response(401, {'error': 'A007', 'message': '만료'});
      });
      await UserService(
        client: ApiClient(httpClient: transport),
      ).withdrawWithApple(
        token: 'apple-identity',
        authorizationCode: 'one-use-code',
        nonce: 'nonce-claim',
      );
      expect(transport.requests, hasLength(3));
      expect(transport.requests[1].uri.path, ApiEndpoints.refresh);
      expect(
        transport.requests[1].headers.values.containsKey('Authorization'),
        false,
      );
      expect(transport.requests.last.bytes, transport.requests.first.bytes);
      expect(
        transport.requests.last.headers.values['Authorization'],
        'Bearer new-access',
      );
    },
  );

  test(
    'withdrawal response loss does not trigger a refresh or repeat the destructive request',
    () async {
      final transport = _Transport(
        (_) async => throw const SocketException('response lost'),
      );
      await expectLater(
        UserService(
          client: ApiClient(httpClient: transport),
        ).withdraw(password: 'current-password'),
        throwsA(isA<SocketException>()),
      );
      expect(transport.requests, hasLength(1));
      expect(await TokenStore.instance.readRefreshToken(), 'old-refresh');
    },
  );

  for (final code in ['A003', 'A016', 'A021']) {
    test('$code is not retried with a new MUNTUM JWT', () async {
      final transport = _Transport(
        (_) async => _Response(401, {'error': code, 'message': '재인증 실패'}),
      );
      await expectLater(
        ApiClient(httpClient: transport).post(
          ApiEndpoints.me,
          authorized: true,
          body: {'token': 'apple-identity'},
        ),
        throwsA(isA<ApiException>()),
      );
      expect(transport.requests, hasLength(1));
      expect(await TokenStore.instance.readRefreshToken(), 'old-refresh');
    });
  }

  test(
    'withdrawn token clears the local session without refresh or replay',
    () async {
      final transport = _Transport(
        (_) async => _Response(401, {
          'error': 'WITHDRAWN_TOKEN',
          'message': '탈퇴된 사용자의 토큰입니다.',
        }),
      );
      await expectLater(
        ApiClient(httpClient: transport).get('/protected', authorized: true),
        throwsA(isA<ApiException>()),
      );
      expect(transport.requests, hasLength(1));
      expect(TokenStore.instance.accessToken, isNull);
      expect(await TokenStore.instance.readRefreshToken(), isNull);
    },
  );

  test(
    'A007 rotates tokens without an Authorization header, then replays once',
    () async {
      final transport = _Transport((request) async {
        if (request.uri.path == ApiEndpoints.refresh) {
          expect(request.headers.values.containsKey('Authorization'), false);
          expect(jsonDecode(utf8.decode(request.bytes)), {
            'refreshToken': 'old-refresh',
          });
          return _Response(200, _rotated);
        }
        return request.headers.values['Authorization'] == 'Bearer new-access'
            ? _Response(200, {'data': 'success'})
            : _Response(401, {'error': 'A007', 'message': '만료'});
      });
      final response = await ApiClient(
        httpClient: transport,
      ).get('/protected', authorized: true);
      expect(response['data'], 'success');
      expect(transport.requests, hasLength(3));
      expect(await TokenStore.instance.readRefreshToken(), 'new-refresh');
    },
  );

  test('failed refresh due to a server outage preserves the token', () async {
    final transport = _Transport(
      (request) async => request.uri.path == ApiEndpoints.refresh
          ? _Response(500, {'error': 'E001', 'message': '서버 오류'})
          : _Response(401, {'error': 'A007', 'message': '만료'}),
    );
    await expectLater(
      ApiClient(httpClient: transport).get('/protected', authorized: true),
      throwsA(isA<ApiException>()),
    );
    expect(transport.requests, hasLength(2));
    expect(await TokenStore.instance.readRefreshToken(), 'old-refresh');
  });

  test(
    'simultaneous expired requests share a single rotating refresh',
    () async {
      final refreshPending = Completer<void>();
      final transport = _Transport((request) async {
        if (request.uri.path == ApiEndpoints.refresh) {
          await refreshPending.future;
          return _Response(200, _rotated);
        }
        return request.headers.values['Authorization'] == 'Bearer new-access'
            ? _Response(200, {'data': 'success'})
            : _Response(401, {'error': 'A007', 'message': '만료'});
      });
      final client = ApiClient(httpClient: transport);
      final requests = Future.wait([
        client.get('/first', authorized: true),
        ApiClient(httpClient: transport).get('/second', authorized: true),
      ]);
      await Future<void>.delayed(Duration.zero);
      refreshPending.complete();
      final responses = await requests;
      expect(responses.map((response) => response['data']), [
        'success',
        'success',
      ]);
      expect(
        transport.requests.where(
          (request) => request.uri.path == ApiEndpoints.refresh,
        ),
        hasLength(1),
      );
    },
  );
}

const _rotated = {
  'data': {
    'accessToken': 'new-access',
    'refreshToken': 'new-refresh',
    'userId': 'user-id',
    'email': 'user@example.com',
  },
};

class _Transport implements HttpClient {
  _Transport(this.respond);
  final Future<_Response> Function(_Request) respond;
  final requests = <_Request>[];
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final request = _Request(method, url, respond);
    requests.add(request);
    return request;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Request implements HttpClientRequest {
  _Request(this.method, this.uri, this.respond);
  @override
  final String method;
  @override
  final Uri uri;
  final Future<_Response> Function(_Request) respond;
  final bytes = <int>[];
  @override
  final _Headers headers = _Headers();
  @override
  void add(List<int> data) => bytes.addAll(data);
  @override
  Future<HttpClientResponse> close() => respond(this);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Headers implements HttpHeaders {
  final values = <String, Object>{};
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) =>
      values[name] = value;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.statusCode, this.body);
  @override
  final int statusCode;
  final Map<String, dynamic> body;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(utf8.encode(jsonEncode(body))).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WithdrawalApplePlatform extends SignInWithApplePlatform {
  final nonces = <String>[];

  @override
  Future<AuthorizationCredentialAppleID> getAppleIDCredential({
    required List<AppleIDAuthorizationScopes> scopes,
    WebAuthenticationOptions? webAuthenticationOptions,
    String? nonce,
    String? state,
  }) async {
    nonces.add(nonce!);
    return AuthorizationCredentialAppleID(
      userIdentifier: 'apple-user',
      givenName: null,
      familyName: null,
      email: null,
      state: state,
      authorizationCode: 'apple-code-${nonces.length}',
      identityToken: 'apple-identity-${nonces.length}',
    );
  }
}
