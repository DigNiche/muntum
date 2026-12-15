import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/components/skeletons/skeleton_primitives.dart';
import 'package:muntum/utils/user_card_layout.dart';

enum SkeletonListType {
  notice,
  managerNotice,
  place,
  report,
  managerReport,
  managerProgram,
  review,
  member,
  application,
  applicationHistory,
  curationStatus,
  curationPost,
  programPicker,
  editorProgramPicker,
  menu,
  profileMenu,
  keywordRow,
}

class ListLayoutSkeleton extends StatelessWidget {
  const ListLayoutSkeleton({
    super.key,
    required this.type,
    this.count = 3,
    this.padding,
    this.spacing,
    this.showCount = false,
    this.showAction = true,
  });
  final SkeletonListType type;
  final int count;
  final EdgeInsetsGeometry? padding;
  final double? spacing;
  final bool showCount;
  final bool showAction;

  @override
  Widget build(BuildContext context) => SkeletonPage(
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showCount) ...[
          SkeletonTextLine(
            style: type == SkeletonListType.member
                ? AppTypography.caption1
                : AppTypography.headline2,
            fraction: .18,
          ),
          SizedBox(height: type == SkeletonListType.member ? 12.h : 8.h),
        ],
        for (var index = 0; index < count; index++) ...[
          ListItemLayoutSkeleton(type: type, showAction: showAction),
          if (index < count - 1) SizedBox(height: spacing ?? 12.h),
        ],
      ],
    ),
  );
}

class ListItemLayoutSkeleton extends StatelessWidget {
  const ListItemLayoutSkeleton({
    super.key,
    required this.type,
    this.showAction = true,
  });
  final SkeletonListType type;
  final bool showAction;

  Widget _line(TextStyle style, [double width = .7]) =>
      SkeletonTextLine(style: style, fraction: width);
  Widget _card(
    Widget child, {
    EdgeInsetsGeometry? padding,
    bool border = false,
  }) => Container(
    padding: padding ?? EdgeInsets.all(16.r),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(10.r),
      border: border ? Border.all(color: AppColors.lineStrong) : null,
    ),
    child: child,
  );

  Widget _author({double? size, double? gap, double? titleGap}) => Row(
    children: [
      SkeletonBlock(width: size ?? 40.r, height: size ?? 40.r, radius: 999),
      SizedBox(width: gap ?? 12.w),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _line(AppTypography.headline3, .38),
            SizedBox(height: titleGap ?? 2.h),
            _line(AppTypography.caption2, .58),
          ],
        ),
      ),
    ],
  );

  Widget _status() => Row(
    children: [
      SkeletonBlock(width: 44.w, height: 22.h, radius: 4.r),
      const Spacer(),
      SkeletonBlock(width: 64.w, height: 12.h),
    ],
  );

  Widget _programTile({
    required double width,
    required double height,
    required double gap,
    bool trailing = false,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SkeletonBlock(width: width, height: height, radius: 6.r),
      SizedBox(width: gap),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _line(AppTypography.headline3, .88),
            SizedBox(height: 5.h),
            _line(AppTypography.caption2, .6),
            SizedBox(height: 5.h),
            _line(AppTypography.caption2, .8),
          ],
        ),
      ),
      if (trailing) ...[
        SizedBox(width: 8.w),
        SkeletonBlock(width: 16.r, height: 20.r),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => switch (type) {
    SkeletonListType.notice => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _line(AppTypography.button2, .7),
        SizedBox(height: 8.h),
        _line(AppTypography.caption1, .3),
      ],
    ),
    SkeletonListType.managerNotice => Padding(
      padding: EdgeInsets.symmetric(vertical: 16.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              children: [
                _line(AppTypography.headline2, .7),
                SizedBox(height: 5.h),
                _line(AppTypography.caption2, .3),
              ],
            ),
          ),
          SizedBox(width: 16.w),
          SkeletonBlock(width: 20.r, height: 20.r),
        ],
      ),
    ),
    SkeletonListType.place => Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Column(
        children: [
          _line(AppTypography.caption2, .5),
          SizedBox(height: 4.h),
          _line(AppTypography.caption3, .78),
        ],
      ),
    ),
    SkeletonListType.report => Column(
      children: [
        _line(AppTypography.button2, .7),
        SizedBox(height: 6.h),
        _line(AppTypography.caption1, .8),
      ],
    ),
    SkeletonListType.managerReport => Padding(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      child: Column(
        children: [
          _line(AppTypography.headline1, .7),
          SizedBox(height: 4.h),
          _line(AppTypography.caption2, .9),
          SizedBox(height: 4.h),
          _line(AppTypography.caption2, .6),
        ],
      ),
    ),
    SkeletonListType.managerProgram => _card(
      ConstrainedBox(
        constraints: BoxConstraints(minHeight: 76.h),
        child: _programTile(
          width: 60.r,
          height: 76.r,
          gap: 14.w,
          trailing: true,
        ),
      ),
    ),
    SkeletonListType.programPicker => _card(
      _programTile(width: 54.r, height: 54.r, gap: 10.w, trailing: true),
      padding: EdgeInsets.all(10.r),
      border: true,
    ),
    SkeletonListType.editorProgramPicker => _card(
      _programTile(width: 60.w, height: 80.w, gap: 16.w),
      padding: EdgeInsets.all(14.r),
      border: true,
    ),
    SkeletonListType.member => _card(
      SizedBox(
        height: UserCardLayout.height(context),
        child: _author(gap: 16.w, titleGap: 4.h),
      ),
      padding: EdgeInsets.symmetric(horizontal: 16.w),
    ),
    SkeletonListType.application => _card(
      Column(
        children: [
          _status(),
          SizedBox(height: 12.h),
          _author(),
        ],
      ),
    ),
    SkeletonListType.review => _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _status(),
          SizedBox(height: 12.h),
          for (final label in ['프로그램명', '장소', '큐레이터'])
            Padding(
              padding: EdgeInsets.only(bottom: 6.h),
              child: Row(
                children: [
                  SizedBox(
                    width: 82.w,
                    child: Text(
                      label,
                      style: AppTypography.caption1.copyWith(
                        color: AppColors.gray500,
                      ),
                    ),
                  ),
                  Expanded(child: _line(AppTypography.body3, .8)),
                ],
              ),
            ),
          if (showAction) ...[
            SizedBox(height: 14.h),
            SkeletonBlock(height: 40.h, radius: 7.r),
          ],
        ],
      ),
    ),
    SkeletonListType.applicationHistory => Padding(
      padding: EdgeInsets.symmetric(vertical: 20.h),
      child: Column(
        children: [
          _status(),
          SizedBox(height: 12.h),
          _line(AppTypography.button1, .7),
          SizedBox(height: 8.h),
          _line(AppTypography.caption2, .35),
        ],
      ),
    ),
    SkeletonListType.curationStatus => _card(
      Column(
        children: [
          _status(),
          SizedBox(height: 13.h),
          _line(AppTypography.headline2, .8),
          SizedBox(height: 4.h),
          _line(AppTypography.caption1, .55),
          if (showAction) ...[
            SizedBox(height: 16.h),
            SkeletonBlock(height: 44.h, radius: 7.r),
          ],
        ],
      ),
    ),
    SkeletonListType.curationPost => Padding(
      padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 20.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _author(),
          SizedBox(height: 18.h),
          _line(AppTypography.headline1, .9),
          SizedBox(height: 14.h),
          for (var index = 0; index < 3; index++)
            _line(AppTypography.body3, index == 2 ? .6 : 1),
          SizedBox(height: 10.h),
          Row(
            spacing: 8.w,
            children: List.generate(
              3,
              (_) => SkeletonBlock(width: 64.r, height: 64.r),
            ),
          ),
          SizedBox(height: 12.h),
          SkeletonBlock(height: 58.h),
        ],
      ),
    ),
    SkeletonListType.menu => SizedBox(
      height: 56.h,
      child: Row(
        children: [
          Expanded(child: _line(AppTypography.body1, .65)),
          Icon(Icons.chevron_right, size: 24.r, color: AppColors.gray400),
        ],
      ),
    ),
    SkeletonListType.profileMenu => Padding(
      padding: EdgeInsets.symmetric(vertical: 20.h),
      child: Row(
        children: [
          Expanded(child: _line(AppTypography.button2, .65)),
          SkeletonBlock(width: 20.w, height: 20.w),
        ],
      ),
    ),
    SkeletonListType.keywordRow => Padding(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Row(
        children: [
          SkeletonBlock(width: 20.r, height: 20.r, radius: 999),
          SizedBox(width: 12.w),
          Expanded(child: _line(AppTypography.body3, .6)),
        ],
      ),
    ),
  };
}
