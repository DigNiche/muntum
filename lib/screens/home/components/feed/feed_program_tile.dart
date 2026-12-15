import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/components/retrying_network_image.dart';

/// The program appearance shared by notes and editor-pick details.
class FeedProgramTile extends StatelessWidget {
  /// Creates a program row with optional navigation and no bookmark action.
  const FeedProgramTile({
    super.key,
    required this.program,
    this.compact = false,
    this.onTap,
  });

  /// The summary to display without requesting program details.
  final FeedProgramData program;

  /// Whether to use the bordered note layout with a small poster slot.
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Row(
      crossAxisAlignment: compact
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular((compact ? 4 : 8).r),
          child: SizedBox(
            width: (compact ? 32 : 80).w,
            height: (compact ? 43 : 107).h,
            child: RetryingNetworkImage(
              url: program.source?.imageUrls.firstOrNull,
              placeholderColor: AppColors.gray100,
            ),
          ),
        ),
        SizedBox(width: (compact ? 16 : 20).w),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: compact ? 0 : 8.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  program.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: compact
                      ? AppTypography.headline3
                      : AppTypography.headline1,
                ),
                SizedBox(height: (compact ? 2 : 4).h),
                Text(
                  program.venue,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption1.copyWith(
                    color: compact ? AppColors.gray500 : AppColors.gray600,
                  ),
                ),
                if (!compact && program.dateText.isNotEmpty)
                  Text(
                    program.dateText,
                    style: AppTypography.caption1.copyWith(
                      color: AppColors.gray600,
                    ),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(width: 8.w),
        Padding(
          padding: EdgeInsets.only(top: compact ? 0 : 8.h),
          child: SvgPicture.asset(
            compact
                ? 'assets/icons/curator_note_next_arrow.svg'
                : 'assets/icons/scrap.svg',
            width: (compact ? 16 : 20).r,
            height: (compact ? 16 : 20).r,
            colorFilter: const ColorFilter.mode(
              AppColors.gray400,
              BlendMode.srcIn,
            ),
          ),
        ),
      ],
    );
    final tile = !compact
        ? content
        : Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.lineStrong),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: content,
          );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: tile,
    );
  }
}
