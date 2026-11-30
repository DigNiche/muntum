import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/retrying_network_image.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/program_model.dart';

class EditorPickProgramTile extends StatelessWidget {
  const EditorPickProgramTile({
    super.key,
    required this.program,
    this.onTap,
    this.onRemove,
  });

  final ProgramModel program;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10.r),
      side: onRemove == null
          ? const BorderSide(color: AppColors.lineStrong)
          : BorderSide.none,
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10.r),
      child: Padding(
        padding: EdgeInsets.all(onRemove == null ? 14.r : 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6.r),
              child: SizedBox(
                width: 60.w,
                height: 80.w,
                child: RetryingNetworkImage(url: program.imageUrls.firstOrNull),
              ),
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    program.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.headline3.copyWith(
                      color: AppColors.gray900,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    program.locationName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption2.copyWith(
                      color: AppColors.gray500,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    program.cardDateText.isEmpty
                        ? '날짜 미정'
                        : program.cardDateText,
                    style: AppTypography.caption2.copyWith(
                      color: AppColors.gray500,
                    ),
                  ),
                ],
              ),
            ),
            if (onRemove != null)
              IconButton(
                tooltip: '프로그램 삭제: ${program.title}',
                onPressed: onRemove,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(Icons.close, size: 16.r, color: AppColors.gray400),
              ),
          ],
        ),
      ),
    ),
  );
}
