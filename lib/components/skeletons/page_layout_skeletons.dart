import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/components/skeletons/skeleton_primitives.dart';
import 'package:muntum/components/skeletons/list_layout_skeleton.dart';

class KeywordChipsSkeleton extends StatelessWidget {
  const KeywordChipsSkeleton({super.key, this.centered = false});
  final bool centered;
  double _height(BuildContext context) {
    final style = centered ? AppTypography.caption2 : AppTypography.button3;
    return MediaQuery.textScalerOf(context).scale(style.fontSize!) *
            style.height! +
        16.h +
        (centered ? 4.w : 2.w);
  }

  @override
  Widget build(BuildContext context) => SkeletonPage(
    padding: EdgeInsets.zero,
    child: Wrap(
      alignment: centered ? WrapAlignment.center : WrapAlignment.start,
      spacing: 8.w,
      runSpacing: 10.h,
      children: [
        for (final width in [92, 124, 104, 140, 84, 116, 100, 134])
          SkeletonBlock(width: width.w, height: _height(context), radius: 999),
      ],
    ),
  );
}

class DocumentSkeleton extends StatelessWidget {
  const DocumentSkeleton({super.key});
  @override
  Widget build(BuildContext context) => SkeletonPage(
    padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 48.h),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var section = 0; section < 3; section++) ...[
          SkeletonTextLine(style: AppTypography.headline1, fraction: .55),
          SizedBox(height: 12.h),
          for (var line = 0; line < 5; line++)
            SkeletonTextLine(
              style: AppTypography.body3,
              fraction: line == 4 ? .6 : 1,
            ),
          SizedBox(height: 24.h),
        ],
      ],
    ),
  );
}

class TermsSettingsSkeleton extends StatelessWidget {
  const TermsSettingsSkeleton({super.key});
  @override
  Widget build(BuildContext context) => SkeletonPage(
    padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 24.h),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ListItemLayoutSkeleton(type: SkeletonListType.menu),
        const ListItemLayoutSkeleton(type: SkeletonListType.menu),
        for (var index = 0; index < 2; index++) ...[
          SizedBox(
            height: 56.h,
            child: Row(
              children: [
                Expanded(
                  child: SkeletonTextLine(
                    style: AppTypography.body1,
                    fraction: .7,
                  ),
                ),
                SkeletonBlock(width: 44.w, height: 24.h, radius: 999),
              ],
            ),
          ),
          SizedBox(
            height: 48.h,
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 120.w,
                child: Text(
                  '약관 내용 보기',
                  style: AppTypography.button3.copyWith(
                    color: AppColors.gray400,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class ApplicationDetailSkeleton extends StatelessWidget {
  const ApplicationDetailSkeleton({super.key});
  @override
  Widget build(BuildContext context) => SkeletonPage(
    padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 40.h),
    child: Container(
      padding: EdgeInsets.all(20.r),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.lineNormal),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SkeletonBlock(height: 22.h, width: 64.w),
              SkeletonBlock(height: 12.h, width: 72.w),
            ],
          ),
          SizedBox(height: 20.h),
          for (var field = 0; field < 3; field++) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                ['프로그램명', '한줄소개', '소개글'][field],
                style: AppTypography.button3.copyWith(color: AppColors.gray900),
              ),
            ),
            SizedBox(height: 8.h),
            for (var line = 0; line < (field == 2 ? 4 : 1); line++)
              SkeletonTextLine(
                style: AppTypography.body1,
                fraction: field == 2 && line == 3 ? .6 : .8,
              ),
            if (field < 2)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 20.h),
                child: const Divider(height: 1, color: AppColors.lineNormal),
              ),
          ],
        ],
      ),
    ),
  );
}

class CurationReviewSkeleton extends StatelessWidget {
  const CurationReviewSkeleton({super.key, this.showLinkedProgram = false});
  final bool showLinkedProgram;
  Widget _field(String label, {int lines = 1}) => Padding(
    padding: EdgeInsets.only(bottom: 22.h),
    child: Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: AppTypography.caption2.copyWith(color: AppColors.gray500),
          ),
        ),
        SizedBox(height: 8.h),
        for (var line = 0; line < lines; line++)
          SkeletonTextLine(
            style: AppTypography.body1,
            fraction: line == lines - 1 ? .7 : 1,
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => SkeletonPage(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 20.h),
          child: Row(
            children: [
              SkeletonBlock(width: 56.r, height: 56.r, radius: 999),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  children: [
                    SkeletonTextLine(
                      style: AppTypography.headline1,
                      fraction: .5,
                    ),
                    SkeletonTextLine(
                      style: AppTypography.caption2,
                      fraction: .7,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(height: 8.h, color: AppColors.backgroundNormal),
        Padding(
          padding: EdgeInsets.fromLTRB(20.w, 22.h, 20.w, 20.h),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text('프로그램 정보', style: AppTypography.headline1),
              ),
              SizedBox(height: 24.h),
              _field('프로그램명'),
              _field('장소'),
              if (showLinkedProgram)
                const ListItemLayoutSkeleton(
                  type: SkeletonListType.programPicker,
                )
              else
                SizedBox(
                  height: 44.h,
                  child: Center(
                    child: Text(
                      '프로그램 검색',
                      style: AppTypography.button3.copyWith(
                        color: AppColors.gray400,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(height: 8.h, color: AppColors.backgroundNormal),
        Padding(
          padding: EdgeInsets.fromLTRB(20.w, 22.h, 20.w, 20.h),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text('작성 내용', style: AppTypography.headline1),
              ),
              SizedBox(height: 24.h),
              _field('한줄소개'),
              _field('소개글', lines: 4),
            ],
          ),
        ),
      ],
    ),
  );
}

class ReportHistorySkeleton extends StatelessWidget {
  const ReportHistorySkeleton({super.key});
  @override
  Widget build(BuildContext context) => SkeletonPage(
    padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 24.h),
    child: Column(
      children: [
        SkeletonTextLine(style: AppTypography.title3, fraction: .8),
        SkeletonTextLine(style: AppTypography.title3, fraction: .65),
        SizedBox(height: 40.h),
        SkeletonTextLine(style: AppTypography.headline2, fraction: .35),
        SizedBox(height: 16.h),
        for (var row = 0; row < 4; row++) ...[
          const ListItemLayoutSkeleton(type: SkeletonListType.report),
          if (row < 3) SizedBox(height: 32.h),
        ],
      ],
    ),
  );
}

class TasteCarouselSkeleton extends StatelessWidget {
  const TasteCarouselSkeleton({super.key});
  @override
  Widget build(BuildContext context) => SkeletonPage(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        SizedBox(height: 12.h),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 40.w),
          child: SkeletonBlock(height: 414.h, radius: 12.r),
        ),
        SizedBox(height: 16.h),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 40.w),
          child: Row(
            spacing: 8.w,
            children: List.generate(
              3,
              (_) => Expanded(child: SkeletonBlock(height: 28.h, radius: 999)),
            ),
          ),
        ),
        SizedBox(height: 16.h),
        SkeletonBlock(width: 36.w, height: 14.h),
      ],
    ),
  );
}
