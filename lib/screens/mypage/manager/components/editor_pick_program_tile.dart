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
  Widget build(BuildContext context) {
    final titleStyle = AppTypography.headline3.copyWith(
      color: AppColors.gray900,
    );
    final titleLineHeight =
        MediaQuery.textScalerOf(context).scale(titleStyle.fontSize!) *
        titleStyle.height!;
    final removeIconSize = 16.r;
    return Material(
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
                  child: RetryingNetworkImage(
                    url: program.imageUrls.firstOrNull,
                  ),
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
                      style: titleStyle,
                    ),
                    SizedBox(height: 8.h),
                    if (program.status == 'HIDDEN' ||
                        program.status == 'DELETED')
                      Text(
                        '숨김·삭제된 프로그램: 제거 또는 교체해주세요.',
                        style: AppTypography.caption2.copyWith(
                          color: AppColors.error,
                        ),
                      ),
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
                  // Keep the touch target, but align the glyph with the first
                  // title line rather than the center of the entire button.
                  alignment: Alignment.topRight,
                  padding: EdgeInsets.only(
                    top: ((titleLineHeight - removeIconSize) / 2).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    Icons.close,
                    size: removeIconSize,
                    color: AppColors.gray400,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
