import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/components/editable_photo_frame.dart';
import 'package:muntum/constants/app_theme.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_program_search_sheet.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_program_tile.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_image_field.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_edit_screen.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_manage_screen.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/utils/image_upload_format.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'support/editor_pick_fixture.dart';

void main() {
  setUp(
    () => AuthState.instance.replace(
      accessToken: 'fixture',
      role: 'MANAGER',
      userId: 'fixture',
    ),
  );
  tearDown(AuthState.instance.clear);
  setUpAll(() async {
    final font = FontLoader('SUIT');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/SUIT-$weight.ttf'));
    }
    await font.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  Future<void> capture(WidgetTester tester, String name) async {
    if (Platform.environment['MUNTUM_EDITOR_PICK_CAPTURE'] != '1') return;
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('edit-preview')),
      );
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '/tmp/muntum-editor-pick-$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ScreenUtilPlusInit(
        designSize: const Size(390, 844),
        builder: (_, _) => RepaintBoundary(
          key: const ValueKey('edit-preview'),
          child: MaterialApp(
            theme: AppTheme.light,
            home: child is EditorPickEditScreen
                ? EditorPickEditScreen(
                    programService: child.programService,
                    imagePicker: child.imagePicker,
                    imagePreparer: child.imagePreparer,
                    editorService: EditorPickService(
                      client: EditorPickFixtureApi(),
                    ),
                  )
                : child is EditorPickManageScreen
                ? EditorPickManageScreen(
                    service: EditorPickService(client: EditorPickFixtureApi()),
                  )
                : child,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openSearch(WidgetTester tester) async {
    await tester.ensureVisible(find.text('프로그램 추가'));
    await tester.tap(find.text('프로그램 추가'));
    await tester.pumpAndSettle();
  }

  Future<void> waitForImage(WidgetTester tester) async {
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (!tester
          .widget<EditorPickImageField>(find.byType(EditorPickImageField))
          .isPicking) {
        return;
      }
    }
    fail('Image validation did not complete.');
  }

  Future<void> addProgram(WidgetTester tester, String id) async {
    await openSearch(tester);
    final item = find.text('프로그램 $id');
    await tester.ensureVisible(item);
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  ButtonSolid submit(WidgetTester tester) => tester.widget<ButtonSolid>(
    find.byWidgetPredicate(
      (widget) => widget is ButtonSolid && widget.text == '등록하기',
    ),
  );

  testWidgets('manage FAB opens the empty registration form', (tester) async {
    await pumpScreen(tester, const EditorPickManageScreen());
    await tester.tap(find.byTooltip('에디터픽 추가'));
    await tester.pumpAndSettle();
    expect(find.byType(EditorPickEditScreen), findsOneWidget);
    expect(find.text('에디터픽 등록'), findsOneWidget);
    expect(find.text('프로그램 정보 (0/5)'), findsOneWidget);
    expect(submit(tester).onTap, isNull);
    expect(tester.takeException(), isNull);
    await capture(tester, 'registration-empty');
  });

  testWidgets(
    'blank search lists programs, selecting adds immediately and can remove',
    (tester) async {
      final service = _Programs();
      await pumpScreen(tester, EditorPickEditScreen(programService: service));
      await tester.enterText(find.byType(TextField).first, '내 에디터픽');
      await openSearch(tester);
      expect(service.calls.single.query, isNull);
      expect(service.calls.single.authorized, isTrue);
      expect(find.text('프로그램 1'), findsOneWidget);
      await capture(tester, 'program-search-all');
      await tester.tap(find.text('프로그램 1'));
      await tester.pumpAndSettle();
      expect(find.byType(EditorPickProgramSearchSheet), findsNothing);
      expect(find.text('프로그램 정보 (1/5)'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        '내 에디터픽',
      );
      await openSearch(tester);
      expect(find.text('프로그램 1').hitTestable(), findsNothing);
      final field = find.descendant(
        of: find.byType(EditorPickProgramSearchSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, '  프로그램 2  ');
      await tester.pump(const Duration(milliseconds: 351));
      await tester.pumpAndSettle();
      expect(service.calls.last.query, '프로그램 2');
      expect(find.text('프로그램 2'), findsWidgets);
      await tester.tap(find.byTooltip('검색어 지우기'));
      await tester.pumpAndSettle();
      expect(service.calls.last.query, isNull);
      await tester.tap(find.text('프로그램 2'));
      await tester.pumpAndSettle();
      expect(find.text('프로그램 정보 (2/5)'), findsOneWidget);
      await tester.tap(find.byTooltip('프로그램 삭제: 프로그램 1'));
      await tester.pumpAndSettle();
      expect(find.text('프로그램 정보 (1/5)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'limits selection to five unique programs and removal enables adding again',
    (tester) async {
      await pumpScreen(
        tester,
        EditorPickEditScreen(programService: _Programs()),
      );
      for (var id = 1; id <= 5; id++) {
        await addProgram(tester, '$id');
      }
      expect(find.text('프로그램 정보 (5/5)'), findsOneWidget);
      expect(find.text('프로그램 추가'), findsNothing);
      await tester.ensureVisible(find.byTooltip('프로그램 삭제: 프로그램 1'));
      await tester.tap(find.byTooltip('프로그램 삭제: 프로그램 1'));
      await tester.pumpAndSettle();
      expect(find.text('프로그램 정보 (4/5)'), findsOneWidget);
      expect(find.text('프로그램 추가'), findsOneWidget);
    },
  );

  testWidgets('all-program list paginates and deduplicates returned IDs', (
    tester,
  ) async {
    final service = _Programs()..paginate = true;
    await pumpScreen(
      tester,
      Scaffold(body: EditorPickProgramSearchSheet(service: service)),
    );
    await tester.ensureVisible(find.text('더 불러오기'));
    await tester.tap(find.text('더 불러오기'));
    await tester.pumpAndSettle();
    expect(service.calls.map((call) => call.page), [0, 1]);
    final tiles = tester.widgetList<EditorPickProgramTile>(
      find.byType(EditorPickProgramTile),
    );
    expect(tiles.map((tile) => tile.program.id).toSet().length, tiles.length);
    expect(find.text('프로그램 3'), findsOneWidget);
  });

  testWidgets(
    'can continue to later pages when the first page is already selected',
    (tester) async {
      final service = _Programs()..paginate = true;
      await pumpScreen(
        tester,
        Scaffold(
          body: EditorPickProgramSearchSheet(
            service: service,
            selectedIds: const {'1', '2'},
          ),
        ),
      );
      expect(find.byType(EditorPickProgramTile), findsNothing);
      await tester.tap(find.text('더 불러오기'));
      await tester.pumpAndSettle();
      expect(find.text('프로그램 3'), findsOneWidget);
      expect(find.text('프로그램 2'), findsNothing);
    },
  );

  testWidgets(
    'pagination failure keeps loaded rows and retries the same page',
    (tester) async {
      final service = _Programs()..paginate = true;
      await pumpScreen(
        tester,
        Scaffold(body: EditorPickProgramSearchSheet(service: service)),
      );
      service.failNext = true;
      await tester.ensureVisible(find.text('더 불러오기'));
      await tester.tap(find.text('더 불러오기'));
      await tester.pumpAndSettle();
      expect(find.text('프로그램 1'), findsOneWidget);
      await tester.ensureVisible(find.textContaining('다시 시도'));
      await tester.tap(find.textContaining('다시 시도'));
      await tester.pumpAndSettle();
      expect(service.calls.map((call) => call.page), [0, 1, 1]);
      expect(find.text('프로그램 3'), findsOneWidget);
    },
  );

  testWidgets('ignores stale requests while searching and after dismissing', (
    tester,
  ) async {
    final first = Completer<PageResponse<ProgramModel>>();
    final service = _Programs()..firstResponse = first;
    await pumpScreen(
      tester,
      Scaffold(body: EditorPickProgramSearchSheet(service: service)),
    );
    await tester.enterText(find.byType(TextField), '프로그램 2');
    await tester.pump(const Duration(milliseconds: 351));
    await tester.pumpAndSettle();
    first.complete(PageResponse.fromList([_program('old')]));
    await tester.pumpAndSettle();
    expect(find.text('프로그램 old'), findsNothing);
    expect(
      tester
          .widget<EditorPickProgramTile>(find.byType(EditorPickProgramTile))
          .program
          .id,
      '2',
    );
    await tester.enterText(find.byType(TextField), '프로그램 3');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed search can retry without leaving the sheet', (
    tester,
  ) async {
    final service = _Programs()..failNext = true;
    await pumpScreen(
      tester,
      Scaffold(body: EditorPickProgramSearchSheet(service: service)),
    );
    expect(find.textContaining('다시 시도'), findsOneWidget);
    await tester.tap(find.textContaining('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('프로그램 1'), findsOneWidget);
  });

  testWidgets(
    'gallery image uses common preparation, landscape frame and safe removal',
    (tester) async {
      final source = File('assets/default_profile_img.jpg').absolute.path;
      final picker = _Picker()..selected = XFile(source);
      await pumpScreen(
        tester,
        EditorPickEditScreen(programService: _Programs(), imagePicker: picker),
      );
      await tester.tap(find.byKey(const ValueKey('editor-pick-add-image')));
      await tester.pumpAndSettle();
      expect(picker.quality, 88);
      expect(picker.source, ImageSource.gallery);
      await waitForImage(tester);
      final frame = tester.widget<EditablePhotoFrame>(
        find.byType(EditablePhotoFrame),
      );
      expect(frame.thumbnailSize.aspectRatio, closeTo(4 / 3, .001));
      expect(find.byKey(const ValueKey('editor-pick-add-image')), findsNothing);
      await tester.enterText(find.byType(TextField).first, '제목');
      await tester.enterText(find.byType(TextField).last, '설명');
      await addProgram(tester, '1');
      expect(submit(tester).onTap, isNotNull);
      await capture(tester, 'registration-filled');
      await tester.ensureVisible(
        find.byKey(const ValueKey('photo-remove-button')),
      );
      await tester.tap(find.byKey(const ValueKey('photo-remove-button')));
      await tester.pumpAndSettle();
      expect(submit(tester).onTap, isNull);
      expect(File(source).existsSync(), isTrue);
    },
  );

  testWidgets(
    'HEIC goes through common JPEG conversion and temporary file is cleaned',
    (tester) async {
      final picker = _Picker()..selected = XFile('/test/photo.heic');
      String? convertedPath;
      int? quality;
      await pumpScreen(
        tester,
        EditorPickEditScreen(
          imagePicker: picker,
          imagePreparer: (path) => prepareImageForUpload(
            path,
            jpegConverter: (source, target, compressionQuality) async {
              quality = compressionQuality;
              convertedPath = target;
              await File('assets/default_profile_img.jpg').copy(target);
              return target;
            },
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('editor-pick-add-image')));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(convertedPath, endsWith('.jpg'));
      expect(quality, 88);
      await waitForImage(tester);
      expect(File(convertedPath!).existsSync(), isTrue);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      expect(File(convertedPath!).existsSync(), isFalse);
    },
  );

  testWidgets(
    'unsupported image remains unselected and gallery cancellation is harmless',
    (tester) async {
      final picker = _Picker()..selected = XFile('/test/not-an-image.txt');
      await pumpScreen(tester, EditorPickEditScreen(imagePicker: picker));
      await tester.tap(find.byKey(const ValueKey('editor-pick-add-image')));
      await tester.pumpAndSettle();
      expect(find.text(supportedUploadImageMessage), findsOneWidget);
      expect(find.byType(EditablePhotoFrame), findsNothing);
      picker.selected = null;
      await tester.tap(find.byKey(const ValueKey('editor-pick-add-image')));
      await tester.pumpAndSettle();
      expect(find.byType(EditablePhotoFrame), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('small-screen sheet fits above the keyboard', (tester) async {
    await pumpScreen(
      tester,
      EditorPickEditScreen(programService: _Programs()),
      size: const Size(320, 640),
    );
    await openSearch(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(find.text('프로그램 검색'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

ProgramModel _program(String id) => ProgramModel.fromJson({
  'id': id,
  'title': '프로그램 $id',
  'venueName': '장소 $id',
  'startDate': '2026-11-01',
  'endDate': '2026-12-31',
});

class _Programs extends ProgramService {
  final calls = <({String? query, int page, bool authorized})>[];
  bool paginate = false;
  bool failNext = false;
  Completer<PageResponse<ProgramModel>>? firstResponse;
  @override
  Future<PageResponse<ProgramModel>> fetchPrograms({
    String? search,
    List<String> keywordNames = const [],
    Filter? chip,
    ProgramSort sort = ProgramSort.latest,
    SortOrder order = SortOrder.desc,
    int page = 0,
    int size = 20,
    bool authorized = false,
  }) async {
    calls.add((query: search, page: page, authorized: authorized));
    if (calls.length == 1 && firstResponse != null) {
      return firstResponse!.future;
    }
    if (failNext) {
      failNext = false;
      throw Exception('offline');
    }
    if (paginate) {
      return PageResponse(
        content: page == 0
            ? [_program('1'), _program('2')]
            : [_program('2'), _program('3')],
        page: page,
        size: 2,
        totalElements: 3,
        totalPages: 2,
        first: page == 0,
        last: page == 1,
        hasPrevious: page > 0,
        hasNext: page == 0,
      );
    }
    return PageResponse.fromList(
      List.generate(6, (index) => _program('${index + 1}'))
          .where((program) => search == null || program.title.contains(search))
          .toList(),
    );
  }
}

class _Picker extends ImagePicker {
  XFile? selected;
  int? quality;
  ImageSource? source;
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    this.source = source;
    quality = imageQuality;
    return selected;
  }
}
