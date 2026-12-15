import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:muntum/utils/editor_pick_image_validation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('accepts a valid JPEG header and supported dimensions', () async {
    await validateEditorPickImage(
      File('assets/default_profile_img.jpg').absolute.path,
    );
  });
  test('rejects a JPEG mislabeled as PNG before upload', () async {
    final dir = await Directory.systemTemp.createTemp(
      'muntum-editor-image-test-',
    );
    final file = await File(
      'assets/default_profile_img.jpg',
    ).copy('${dir.path}/mislabeled.png');
    addTearDown(() async {
      await file.delete();
      await dir.delete();
    });
    await expectLater(
      validateEditorPickImage(file.path),
      throwsA(isA<FormatException>()),
    );
  });
  test('rejects empty files and files larger than 10 MiB', () async {
    final dir = await Directory.systemTemp.createTemp(
      'muntum-editor-size-test-',
    );
    final file = await File('${dir.path}/cover.jpg').create();
    addTearDown(() async {
      await file.delete();
      await dir.delete();
    });
    await expectLater(
      validateEditorPickImage(file.path),
      throwsA(isA<FormatException>()),
    );
    final handle = await file.open(mode: FileMode.write);
    await handle.truncate(10 * 1024 * 1024 + 1);
    await handle.close();
    await expectLater(
      validateEditorPickImage(file.path),
      throwsA(isA<FormatException>()),
    );
  });
  test('enforces both maximum side length and 16 million pixel limit', () {
    validateEditorPickImageDimensions(4000, 4000);
    validateEditorPickImageDimensions(8192, 1);
    expect(
      () => validateEditorPickImageDimensions(8193, 1),
      throwsFormatException,
    );
    expect(
      () => validateEditorPickImageDimensions(4000, 4001),
      throwsFormatException,
    );
    expect(
      () => validateEditorPickImageDimensions(0, 4000),
      throwsFormatException,
    );
  });
}
