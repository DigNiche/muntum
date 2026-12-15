import 'dart:ui' as ui;
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/border_radius.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';

/// The shared toast appearance for snack bars and page overlays.
class AppToastContent extends StatelessWidget {
  const AppToastContent({
    super.key,
    required this.message,
    this.isError = false,
    this.showIcon = true,
    this.maxLines = 2,
  });

  final String message;
  final bool isError;
  final bool showIcon;
  final int maxLines;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppBorderRadius.radius_8),
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: AppColors.dimStrong,
          borderRadius: BorderRadius.circular(AppBorderRadius.radius_8),
        ),
        child: Row(
          children: [
            if (showIcon) ...[
              Container(
                width: 16.r,
                height: 16.r,
                decoration: BoxDecoration(
                  color: isError ? AppColors.white : AppColors.primary600,
                  shape: BoxShape.circle,
                ),
                child: SvgPicture.asset(
                  isError ? 'assets/icons/error.svg' : 'assets/icons/check.svg',
                  width: 14.r,
                  colorFilter: ColorFilter.mode(
                    isError ? AppColors.error : AppColors.white,
                    BlendMode.srcIn,
                  ),
                ),
              ),
              SizedBox(width: 10.w),
            ],
            Expanded(
              child: Text(
                message,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.headline3.copyWith(color: AppColors.white),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
