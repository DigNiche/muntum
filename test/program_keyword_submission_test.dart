import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_client.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/app_toast_content.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/models/admin_curation_model.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/models/report_model.dart';
import 'package:muntum/screens/mypage/manager/program_edit_screen.dart';
import 'package:muntum/services/admin_curation_service.dart';
import 'package:muntum/services/keyword_service.dart';
import 'package:muntum/services/program_service.dart';

const _preview = Key('program-keywords-preview');

Future<void> _capture(WidgetTester tester, String name) async {
  if (Platform.environment['MUNTUM_PROGRAM_CAPTURE'] != '1') return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_preview),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      '/tmp/muntum-$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  for (final mode in ['approve', 'create', 'unchanged', 'changed']) {
    testWidgets(
      '$mode sends the expected keywords and retains the draft on P006',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final client = _Client();
        final editing = mode == 'unchanged' || mode == 'changed';
        final approval = mode == 'approve';
        final report = ReportModel(
          id: 'report',
          programName: '겸재 정선',
          reason: '조선의 눈으로 조선을 그리다',
          place: const ReportPlace(name: '대구간송미술관', address: '대구 수성구 미술관로 70'),
          createdAt: DateTime(2026),
        );
        final program = ProgramModel.fromJson({
          'id': 'program-id',
          'title': report.programName,
          'curation': report.reason,
          'venueName': report.place.name,
          'address': report.place.address,
          'startDate': '2026-12-01',
          'operatingHours': '10:00~18:00',
          'price': '무료',
          'free': true,
          'keywords': [
            {'id': '1', 'name': '미술'},
          ],
        });
        await tester.pumpWidget(
          ScreenUtilPlusInit(
            designSize: const Size(390, 844),
            builder: (_, _) => RepaintBoundary(
              key: _preview,
              child: MaterialApp(
                theme: AppTheme.light,
                home: ProgramEditScreen(
                  program: editing ? program : null,
                  initialReport: editing ? null : report,
                  approvalCuration: approval
                      ? AdminCurationModel.fromJson({
                          'id': 'note-id',
                          'content': report.reason,
                          'status': 'PENDING',
                        })
                      : null,
                  keywordService: KeywordService(client: client),
                  programService: ProgramService(client: client),
                  adminCurationService: AdminCurationService(client: client),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tap(Finder target) async {
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        Finder field(String hint) => find
            .byWidgetPredicate(
              (w) => w is TextField && w.decoration?.hintText == hint,
            )
            .first;
        Future<void> fill(String hint, String value) async {
          await tester.ensureVisible(field(hint));
          await tester.enterText(field(hint), value);
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
        }

        final submit = find.text(editing ? '저장하기' : '등록하기');
        ButtonSolid button() => tester.widget<ButtonSolid>(
          find.ancestor(of: submit, matching: find.byType(ButtonSolid)),
        );
        if (!editing) {
          await tap(find.text('작성하기').last);
          await fill('예: 2026.07.14', '2026.12.01');
          await fill('예: 월-목 11:00~20:00', '10:00~18:00');
          if (!approval) await fill('예: 무료 / 10,000원', '무료');
          await tap(find.text('작성완료'));
          expect(button().onTap, isNull);
          if (approval) await _capture(tester, 'approval-disabled');
          await tap(find.text('작성하기').first);
          await tap(find.text('작성완료'));
          expect(
            find.widgetWithText(AppToastContent, '키워드를 선택해주세요.'),
            findsOneWidget,
          );
          expect(client.requests, isEmpty);
          if (approval) await _capture(tester, 'approval-required');
          await tester.pump(const Duration(seconds: 3));
          await tester.pumpAndSettle();
        } else {
          await tap(find.widgetWithText(TextButton, '수정').first);
          await fill('프로그램명을 입력해주세요.', '겸재 정선 특별전');
        }
        if (mode != 'unchanged') {
          await tap(field('키워드를 선택해주세요.'));
          await tap(find.text('한국화'));
          await tap(find.text(editing ? '(2/3) 완료' : '(1/3) 완료'));
        }
        await tap(find.text('작성완료'));
        expect(button().onTap, isNotNull);
        if (approval) await _capture(tester, 'approval-enabled');
        await tap(submit);
        final request = client.requests.single;
        expect(
          request['path'],
          approval
              ? '/api/v1/manager/curations/note-id/approve-new'
              : editing
              ? '/api/v1/programs/program-id'
              : '/api/v1/programs',
        );
        final json = request['program'] as Map<String, dynamic>;
        if (mode == 'unchanged') {
          expect(json.containsKey('keywordNames'), isFalse);
        } else {
          expect(json['keywordNames'], [if (editing) '미술', '한국화']);
        }
        if (editing) expect(json['title'], '겸재 정선 특별전');
        expect(find.text('키워드를 하나 이상 선택해 주세요.'), findsOneWidget);
        expect(
          tester.widget<AppToastContent>(find.byType(AppToastContent)).isError,
          isTrue,
        );
        expect(find.byType(ProgramEditScreen), findsOneWidget);
        if (Platform.environment['MUNTUM_PROGRAM_CAPTURE'] == '1') {
          await _capture(tester, '$mode-p006');
          await tester.runAsync(
            () => File(
              '/tmp/muntum-$mode.json',
            ).writeAsString(jsonEncode(request)),
          );
        }
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
      },
    );
  }
}

class _Client extends ApiClient {
  final requests = <Map<String, dynamic>>[];
  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authorized = false,
  }) async => {
    'data': [
      {'id': '1', 'name': '미술'},
      {'id': '2', 'name': '한국화'},
    ],
  };

  Future<Map<String, dynamic>> _reject(
    String method,
    String path,
    Map<String, dynamic> program,
  ) async {
    requests.add({'method': method, 'path': path, 'program': program});
    throw const ApiException(
      statusCode: 400,
      code: 'P006',
      message: 'server validation failed',
    );
  }

  @override
  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required Map<String, dynamic> jsonPart,
    String jsonFieldName = 'program',
    List<String> filePaths = const [],
    String fileFieldName = 'images',
    bool authorized = false,
  }) => _reject('POST', path, jsonPart);

  @override
  Future<Map<String, dynamic>> putMultipart(
    String path, {
    required Map<String, dynamic> jsonPart,
    String jsonFieldName = 'program',
    List<String> filePaths = const [],
    String fileFieldName = 'images',
    bool authorized = false,
  }) => _reject('PUT', path, jsonPart);
}
