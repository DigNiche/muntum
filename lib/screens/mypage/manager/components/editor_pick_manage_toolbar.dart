import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';

class EditorPickManageToolbar extends StatelessWidget {
  const EditorPickManageToolbar({super.key, required this.onSortTap});

  final VoidCallback onSortTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 8.h),
    child: Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton(
        onPressed: onSortTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.gray800,
          side: const BorderSide(color: AppColors.lineStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.r),
          ),
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
          minimumSize: Size(0, 34.h),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('등록순', style: AppTypography.body3),
            SizedBox(width: 4.w),
            Icon(
              Icons.keyboard_arrow_down,
              size: 16.r,
              color: AppColors.gray500,
            ),
          ],
        ),
      ),
    ),
  );
}
