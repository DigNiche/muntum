import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/components/content_skeleton.dart';

class EditorPickManageCard extends StatelessWidget {
  const EditorPickManageCard({
    super.key,
    required this.title,
    required this.onMoreTap,
    this.programCount,
    this.thumbnail,
    this.onTap,
  }) : isLoading = false;

  const EditorPickManageCard.skeleton({super.key})
    : title = '',
      programCount = null,
      thumbnail = null,
      onMoreTap = null,
      onTap = null,
      isLoading = true;

  final String title;
  final int? programCount;
  final Widget? thumbnail;
  final VoidCallback? onMoreTap;
  final VoidCallback? onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: isLoading ? '에디터픽 불러오는 중' : null,
      child: ExcludeSemantics(
        excluding: isLoading,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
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
                    key: const ValueKey('editor-pick-manage-thumbnail'),
                    width: 88.w,
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: isLoading
                          ? SkeletonBlock(height: 66.w, radius: 8.r)
                          : thumbnail ?? const _ThumbnailPlaceholder(),
                    ),
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLoading)
                        _TextSkeleton(
                          style: AppTypography.headline1,
                          sample: '에디터픽 제목\n에디터픽 제목',
                          lines: 2,
                        )
                      else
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
                          if (isLoading)
                            SizedBox(
                              width: 24.w,
                              child: _TextSkeleton(
                                style: AppTypography.caption1,
                                sample: '0',
                              ),
                            )
                          else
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
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 44,
                  ),
                  icon: Icon(
                    Icons.more_vert,
                    size: 20.r,
                    color: AppColors.gray400,
                  ),
                  onPressed: onMoreTap,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TextSkeleton extends StatelessWidget {
  const _TextSkeleton({
    required this.style,
    required this.sample,
    this.lines = 1,
  });
  final TextStyle style;
  final String sample;
  final int lines;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      // Let the actual font and text scaler reserve the same line boxes.
      SizedBox(
        width: double.infinity,
        child: Opacity(
          opacity: 0,
          child: Text(sample, maxLines: lines, style: style),
        ),
      ),
      Positioned.fill(
        child: Column(
          children: [
            for (var line = 0; line < lines; line++)
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: line == 0 ? 1 : .72,
                    child: SkeletonBlock(height: style.fontSize! * .8),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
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
