import 'dart:io';
import 'dart:ui' as ui;

/// Checks the editor-pick image's encoded size, actual format, and dimensions.
Future<void> validateEditorPickImage(String path) async {
  final file = File(path);
  final size = await file.length();
  if (size == 0) throw const FormatException('비어 있는 이미지는 사용할 수 없어요.');
  if (size > 10 * 1024 * 1024) {
    throw const FormatException('대표 이미지는 10 MiB 이하로 선택해주세요.');
  }
  final header = await file
      .openRead(0, size < 16 ? size : 16)
      .expand((chunk) => chunk)
      .toList();
  bool starts(List<int> signature) =>
      header.length >= signature.length &&
      List.generate(
        signature.length,
        (index) => header[index] == signature[index],
      ).every((value) => value);
  final lower = path.toLowerCase();
  final matches =
      (starts([255, 216, 255]) &&
          (lower.endsWith('.jpg') || lower.endsWith('.jpeg'))) ||
      (starts([137, 80, 78, 71, 13, 10, 26, 10]) && lower.endsWith('.png')) ||
      (starts([71, 73, 70, 56]) && lower.endsWith('.gif')) ||
      (starts([82, 73, 70, 70]) &&
          header.length >= 12 &&
          String.fromCharCodes(header.sublist(8, 12)) == 'WEBP' &&
          lower.endsWith('.webp'));
  if (!matches) {
    throw const FormatException('파일 형식과 실제 이미지가 일치하지 않아요. 다른 이미지를 선택해주세요.');
  }
  final buffer = await ui.ImmutableBuffer.fromFilePath(path);
  ui.ImageDescriptor? descriptor;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    validateEditorPickImageDimensions(descriptor.width, descriptor.height);
  } finally {
    descriptor?.dispose();
    buffer.dispose();
  }
}

/// Validates header dimensions without allocating a full-resolution bitmap.
void validateEditorPickImageDimensions(int width, int height) {
  if (width <= 0 ||
      height <= 0 ||
      width > 8192 ||
      height > 8192 ||
      width * height > 16000000) {
    throw const FormatException(
      '대표 이미지는 가로·세로 8,192px 이하, 총 1,600만 픽셀 이하로 선택해주세요.',
    );
  }
}
