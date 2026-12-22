import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';

class VibeMateKeywordPrompt extends StatelessWidget {
  const VibeMateKeywordPrompt({super.key, required this.onAddKeywords});

  final VoidCallback onAddKeywords;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 56.h),
    child: Container(
      key: const ValueKey('vibe-mate-keyword-prompt'),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: AppColors.backgroundNormal,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SvgPicture.asset(
            'assets/icons/heart_filled.svg',
            width: 20.r,
            height: 20.r,
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '아직 취향이 비슷한 사용자를 찾지 못했어요',
                  style: AppTypography.headline2.copyWith(
                    color: AppColors.gray900,
                  ),
                ),
                SizedBox(height: 12.h),
                IntrinsicWidth(
                  child: ButtonSolid(
                    text: '취향 키워드 추가하기',
                    textColor: AppColors.white,
                    boxColor: AppColors.black,
                    textStyle: AppTypography.button3,
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 6.h,
                    ),
                    centerLeading: true,
                    leading: SvgPicture.asset(
                      'assets/icons/plus.svg',
                      width: 16.r,
                      height: 16.r,
                      colorFilter: const ColorFilter.mode(
                        AppColors.white,
                        BlendMode.srcIn,
                      ),
                    ),
                    onTap: onAddKeywords,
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

class VibeMateKeywordBanner extends StatelessWidget {
  const VibeMateKeywordBanner({super.key, required this.onAddKeywords});

  final VoidCallback onAddKeywords;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 56.h),
    child: Material(
      color: AppColors.backgroundNormal,
      borderRadius: BorderRadius.circular(8.r),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label: '취향 키워드 추가하기',
        child: InkWell(
          onTap: onAddKeywords,
          child: Padding(
            padding: EdgeInsets.all(16.r),
            child: Row(
              children: [
                SvgPicture.asset(
                  'assets/icons/heart_filled.svg',
                  width: 20.r,
                  height: 20.r,
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Text(
                    '취향 키워드를 추가하면\n더 많은 추천을 받을 수 있어요',
                    style: AppTypography.headline2.copyWith(
                      color: AppColors.gray800,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                SvgPicture.asset(
                  'assets/icons/plus.svg',
                  width: 24.r,
                  height: 24.r,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
