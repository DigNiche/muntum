import 'dart:io';

import 'package:dotted_decoration/dotted_decoration.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/editable_photo_frame.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/components/retrying_network_image.dart';

class EditorPickImageField extends StatelessWidget {
  const EditorPickImageField({
    super.key,
    required this.onAdd,
    required this.onRemove,
    this.imagePath,
    this.isPicking = false,
    this.imageUrl,
  });
  final String? imagePath;
  final bool isPicking;
  final String? imageUrl;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    // Only editor picks use a landscape frame. Other photo inputs stay unchanged.
    final size = Size(104.w, 78.w);
    final path = imagePath;
    if (path != null || imageUrl?.isNotEmpty == true) {
      return EditablePhotoFrame(
        thumbnailSize: size,
        topOffset: -6.r,
        rightOffset: -6.r,
        buttonSize: 22.r,
        iconSize: 14.r,
        onRemove: onRemove,
        thumbnail: ClipRRect(
          borderRadius: BorderRadius.circular(8.r),
          child: path == null
              ? RetryingNetworkImage(url: imageUrl)
              : Image.file(
                  File(path),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const ColoredBox(color: AppColors.gray100),
                ),
        ),
      );
    }
    return Semantics(
      button: true,
      label: '대표 이미지 추가',
      child: GestureDetector(
        onTap: isPicking ? null : onAdd,
        child: Container(
          key: const ValueKey('editor-pick-add-image'),
          width: size.width,
          height: size.height,
          decoration: DottedDecoration(
            color: AppColors.gray300,
            borderRadius: BorderRadius.circular(8.r),
            shape: Shape.box,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, size: 24.r, color: AppColors.gray700),
              SizedBox(height: 6.h),
              Text(
                isPicking ? '준비 중' : '(0/1)',
                style: AppTypography.caption2.copyWith(
                  color: AppColors.gray600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
