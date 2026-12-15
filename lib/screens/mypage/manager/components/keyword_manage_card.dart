import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/keyword_model.dart';

/// A keyword row with the design's 50-point minimum height and edit target.
class KeywordManageCard extends StatelessWidget {
  const KeywordManageCard({
    super.key,
    required this.keyword,
    required this.onEdit,
  });

  /// The server-provided keyword displayed in this row.
  final KeywordModel keyword;

  /// The edit action owned by the management screen.
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onEdit,
    child: Container(
      constraints: BoxConstraints(minHeight: 50.h),
      padding: EdgeInsets.fromLTRB(16.w, 3.h, 2.w, 3.h),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              keyword.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.headline1.copyWith(
                color: AppColors.gray900,
                fontWeight: FontWeight.w300,
              ),
            ),
          ),
          IconButton(
            tooltip: '${keyword.name} 수정',
            onPressed: onEdit,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints(minWidth: 44.w, minHeight: 44.h),
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: SvgPicture.asset(
              'assets/icons/edit.svg',
              width: 16.r,
              height: 16.r,
              colorFilter: const ColorFilter.mode(
                AppColors.gray400,
                BlendMode.srcIn,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
