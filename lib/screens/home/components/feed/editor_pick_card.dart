import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/components/retrying_network_image.dart';

/// The shared editor-pick cover used by both the feed and the full list.
class EditorPickCard extends StatelessWidget {
  /// Creates a selectable cover using its server image.
  const EditorPickCard({super.key, required this.pick, required this.onTap});

  /// The presentation data for this cover.
  final EditorPickData pick;

  /// The action owned by the screen rather than the reusable card.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: pick.programCount == null
        ? pick.title
        : '${pick.title}, 프로그램 ${pick.programCount}개',
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AspectRatio(
        aspectRatio: 330 / 248,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10.r),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (pick.imageUrl?.isNotEmpty == true)
                RetryingNetworkImage(url: pick.imageUrl)
              else
                const ColoredBox(color: AppColors.gray700),
              if (pick.imageUrl?.isNotEmpty == true)
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xA6000000)],
                    ),
                  ),
                ),
              Positioned(
                left: 24.w,
                right: 24.w,
                bottom: 24.h,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (pick.programCount != null)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 2.h,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(99.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.content_copy,
                              size: 14.r,
                              color: AppColors.white,
                            ),
                            SizedBox(width: 2.w),
                            Text(
                              '${pick.programCount}',
                              style: AppTypography.caption1.copyWith(
                                color: AppColors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (pick.programCount != null) SizedBox(height: 8.h),
                    Text(
                      pick.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.title3.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
