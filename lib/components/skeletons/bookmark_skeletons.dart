import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/components/skeletons/skeleton_primitives.dart';

class BookmarkGridSkeleton extends StatelessWidget {
  const BookmarkGridSkeleton({
    super.key,
    this.count = 4,
    this.showCount = true,
  });
  final int count;
  final bool showCount;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (showCount) ...[
        SkeletonTextLine(style: AppTypography.headline2, fraction: .3),
        SizedBox(height: 16.h),
      ],
      LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: 12.w,
          runSpacing: 32.h,
          children: [
            for (var index = 0; index < count; index++)
              SizedBox(
                width: (constraints.maxWidth - 14.w) / 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SkeletonBlock(
                      key: ValueKey('bookmark-skeleton-poster-$index'),
                      height: 213.h,
                      radius: 8.r,
                    ),
                    SizedBox(height: 12.h),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4.w),
                      child: Column(
                        children: [
                          SkeletonTextLine(
                            style: AppTypography.headline1,
                            fraction: .9,
                          ),
                          SkeletonTextLine(
                            style: AppTypography.headline1,
                            fraction: .65,
                          ),
                          SizedBox(height: 4.h),
                          SkeletonTextLine(
                            style: AppTypography.caption1,
                            fraction: .6,
                          ),
                          SizedBox(height: 2.h),
                          SkeletonTextLine(
                            style: AppTypography.caption1,
                            fraction: .9,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class VisitRecordSkeleton extends StatelessWidget {
  const VisitRecordSkeleton({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 20.h),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 40.w,
          child: Column(
            children: [
              SkeletonBlock(
                key: const ValueKey('visit-skeleton-poster'),
                width: 40.w,
                height: 53.h,
                radius: 8.r,
              ),
              SizedBox(height: 20.h),
              SkeletonBlock(width: 1.w, height: 126.h, radius: 0),
            ],
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                key: const ValueKey('visit-skeleton-body'),
                padding: EdgeInsets.all(16.r),
                decoration: BoxDecoration(
                  color: AppColors.gray50,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Column(
                  children: [
                    SkeletonTextLine(
                      style: AppTypography.headline1,
                      fraction: .85,
                    ),
                    SizedBox(height: 20.h),
                    Row(
                      children: [
                        SkeletonBlock(width: 20.r, height: 20.r, radius: 999),
                        SizedBox(width: 6.w),
                        Expanded(
                          child: SkeletonTextLine(
                            style: AppTypography.caption1,
                            fraction: .4,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    for (var index = 0; index < 3; index++)
                      SkeletonTextLine(
                        style: AppTypography.body3,
                        fraction: index == 2 ? .6 : 1,
                      ),
                  ],
                ),
              ),
              SizedBox(height: 8.h),
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: EdgeInsets.all(6.r),
                  child: SkeletonBlock(width: 16.r, height: 16.r),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
