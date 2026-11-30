import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';

class EditorPickManageCard extends StatelessWidget {
  const EditorPickManageCard({
    super.key,
    required this.title,
    required this.onMoreTap,
    this.programCount,
    this.thumbnail,
  });

  final String title;
  final int? programCount;
  final Widget? thumbnail;
  final VoidCallback onMoreTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8.r),
            child: SizedBox(
              width: 88.w,
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: thumbnail ?? const _ThumbnailPlaceholder(),
              ),
            ),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headline1.copyWith(
                    color: AppColors.gray900,
                  ),
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Icon(
                      Icons.library_books,
                      color: AppColors.gray400,
                      size: 14.r,
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      '${programCount ?? 'N'}',
                      style: AppTypography.caption1.copyWith(
                        color: AppColors.gray500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: 4.w),
          IconButton(
            tooltip: '에디터픽 더보기',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 44),
            icon: Icon(Icons.more_vert, size: 20.r, color: AppColors.gray400),
            onPressed: onMoreTap,
          ),
        ],
      ),
    );
  }
}

class _ThumbnailPlaceholder extends StatelessWidget {
  const _ThumbnailPlaceholder();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.gray100,
    child: Center(
      child: Icon(Icons.image_outlined, color: AppColors.gray300, size: 24.r),
    ),
  );
}
