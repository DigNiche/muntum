import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/components/skeletons/skeleton_primitives.dart';

class ProgramCarouselSkeleton extends StatelessWidget {
  const ProgramCarouselSkeleton({super.key});
  @override
  Widget build(BuildContext context) => SkeletonPage(
    padding: EdgeInsets.zero,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 48.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12.w,
        children: [
          for (var index = 0; index < 3; index++)
            SizedBox(
              width: 160.w,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SkeletonBlock(height: 213.h, radius: 8.r),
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
                          fraction: .6,
                        ),
                        SizedBox(height: 4.h),
                        SkeletonTextLine(
                          style: AppTypography.caption1,
                          fraction: .7,
                        ),
                        SizedBox(height: 2.h),
                        SkeletonTextLine(
                          style: AppTypography.caption1,
                          fraction: .95,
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
  );
}

/// Loading content for the two-row popular-program carousel, without its heading.
class HotProgramsSkeleton extends StatelessWidget {
  const HotProgramsSkeleton({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 56.h),
    child: Column(
      spacing: 16.h,
      children: [
        for (var index = 0; index < 2; index++)
          Row(
            children: [
              SkeletonBlock(width: 80.w, height: 107.h, radius: 8.r),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  children: [
                    SkeletonTextLine(style: AppTypography.headline3),
                    SkeletonTextLine(style: AppTypography.caption2),
                    SkeletonTextLine(style: AppTypography.caption2),
                  ],
                ),
              ),
            ],
          ),
      ],
    ),
  );
}

class MapLayoutSkeleton extends StatelessWidget {
  const MapLayoutSkeleton({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: '지도 불러오는 중',
    child: ColoredBox(
      color: AppColors.gray100,
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: constraints.maxHeight * .26,
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
                child: ColoredBox(
                  color: AppColors.white,
                  child: Column(
                    children: [
                      SizedBox(
                        height: 32.h,
                        child: Center(
                          child: Container(
                            width: 40.w,
                            height: 4.h,
                            decoration: BoxDecoration(
                              color: AppColors.gray400,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: SkeletonPage(
                          padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.h),
                          child: Column(
                            children: [
                              SkeletonTextLine(
                                style: AppTypography.headline2,
                                fraction: .32,
                              ),
                              SizedBox(height: 16.h),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SkeletonBlock(
                                    width: 80.w,
                                    height: 107.h,
                                    radius: 8.r,
                                  ),
                                  SizedBox(width: 16.w),
                                  Expanded(
                                    child: Column(
                                      children: [
                                        SkeletonTextLine(
                                          style: AppTypography.headline3,
                                        ),
                                        SkeletonTextLine(
                                          style: AppTypography.caption2,
                                        ),
                                        SkeletonTextLine(
                                          style: AppTypography.caption2,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
