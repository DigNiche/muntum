import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/services/editor_pick_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStore.instance.saveTokens(
      accessToken: 'wire-access',
      refreshToken: 'wire-refresh',
      role: 'MANAGER',
    );
  });
  tearDown(() => TokenStore.instance.clear());
  for (final variant in [
    (method: 'POST', image: true),
    (method: 'PUT', image: false),
    (method: 'PUT', image: true),
  ]) {
    test(
      '${variant.method} sends exact editorPick/image multipart bytes; image=${variant.image}',
      () async {
        final transport = _HttpClient();
        final service = EditorPickService(
          client: ApiClient(httpClient: transport),
        );
        final result = await service.save(
          id: variant.method == 'PUT' ? 'wire-pick' : null,
          title: '제목',
          description: '본문',
          programIds: ['program-3', 'program-1'],
          imagePath: variant.image ? 'assets/default_profile_img.jpg' : null,
        );
        final payload = utf8.decode(
          transport.request.bytes,
          allowMalformed: true,
        );
        expect(transport.method, variant.method);
        expect(
          transport.uri.path,
          variant.method == 'POST'
              ? '/api/v1/manager/editor-picks'
              : '/api/v1/manager/editor-picks/wire-pick',
        );
        expect(
          transport.request.headers.values['Authorization'],
          'Bearer wire-access',
        );
        expect(
          transport.request.headers.values['Content-Type'],
          startsWith('multipart/form-data; boundary='),
        );
        expect(payload, contains('name="editorPick"'));
        expect(
          payload,
          contains('Content-Type: application/json; charset=utf-8'),
        );
        expect(payload, contains('"programIds":["program-3","program-1"]'));
        expect(payload.contains('name="image"'), variant.image);
        expect(payload, isNot(contains('name="images"')));
        expect(payload.contains('Content-Type: image/jpeg'), variant.image);
        expect(payload.contains('filename='), variant.image);
        expect(result.id, 'wire-pick');
      },
    );
  }
}

class _HttpClient implements HttpClient {
  late String method;
  late Uri uri;
  late _Request request;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    this.method = method;
    uri = url;
    return request = _Request(method == 'POST' ? 201 : 200);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Request implements HttpClientRequest {
  _Request(this.status);
  final int status;
  final bytes = <int>[];
  @override
  final _Headers headers = _Headers();

  @override
  void add(List<int> data) => bytes.addAll(data);

  @override
  Future<HttpClientResponse> close() async => _Response(status);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Headers implements HttpHeaders {
  final values = <String, Object>{};
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name] = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.statusCode);
  @override
  final int statusCode;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream.value(
        utf8.encode(
          jsonEncode({
            'data': {
              'id': 'wire-pick',
              'title': '제목',
              'description': '본문',
              'programs': [],
            },
          }),
        ),
      ).listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
