import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/keyword_model.dart';

/// A keyword row with separate editing and linked program actions.
class KeywordManageCard extends StatelessWidget {
  const KeywordManageCard({
    super.key,
    required this.keyword,
    required this.onEdit,
    required this.onPrograms,
    required this.count,
  });

  /// The server-provided keyword displayed in this row.
  final KeywordModel keyword;

  /// The edit action owned by the management screen.
  final VoidCallback onEdit;
  final VoidCallback onPrograms;
  final Future<int> Function() count;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onEdit,
    child: Container(
      constraints: BoxConstraints(minHeight: 58.h),
      padding: EdgeInsets.only(left: 16.w),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        children: [
          Tooltip(
            message: '${keyword.name} 수정',
            child: SvgPicture.asset(
              'assets/icons/edit.svg',
              width: 16.r,
              height: 16.r,
              colorFilter: const ColorFilter.mode(
                AppColors.gray400,
                BlendMode.srcIn,
              ),
            ),
          ),
          SizedBox(width: 8.w),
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
          Tooltip(
            message: '${keyword.name} 연결 프로그램',
            child: GestureDetector(
              key: ValueKey('keyword-programs-${keyword.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: onPrograms,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: 58.h),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FutureBuilder<int>(
                        future: count(),
                        builder: (_, snapshot) => Text(
                          snapshot.hasError
                              ? '–'
                              : snapshot.data?.toString() ?? '…',
                          style: AppTypography.caption2.copyWith(
                            color: AppColors.gray600,
                          ),
                        ),
                      ),
                      SvgPicture.asset(
                        'assets/icons/arrow_right-small.svg',
                        width: 16.r,
                        height: 16.r,
                        colorFilter: const ColorFilter.mode(
                          AppColors.gray600,
                          BlendMode.srcIn,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
