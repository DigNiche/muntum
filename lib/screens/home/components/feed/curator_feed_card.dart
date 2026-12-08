import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/feed_image_slot.dart';
import 'package:muntum/screens/home/components/feed/feed_program_tile.dart';

/// The static curator-note layout, deliberately without tap or like callbacks.
class CuratorFeedCard extends StatelessWidget {
  /// Creates a card from supplied data rather than calling a service.
  const CuratorFeedCard({super.key, required this.post});

  /// The authored text, like state, and reserved photo count.
  final CuratorFeedPostData post;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20.w, 28.h, 20.w, 24.h),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Stack(
              children: [
                FeedImageSlot(width: 40.r, height: 40.r, radius: 999),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: SvgPicture.asset(
                    'assets/icons/curator_badge.svg',
                    width: 16.r,
                    height: 16.r,
                  ),
                ),
              ],
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(post.author, style: AppTypography.headline3),
                  SizedBox(height: 4.h),
                  Text(
                    post.dateText,
                    style: AppTypography.caption1.copyWith(
                      color: AppColors.gray500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 20.h),
        Text(
          post.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.headline2.copyWith(color: AppColors.gray900),
        ),
        SizedBox(height: 8.h),
        Text(
          post.body,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.body2.copyWith(color: AppColors.gray600),
        ),
        if (post.photoCount > 0) ...[
          SizedBox(height: 16.h),
          SizedBox(
            height: 107.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: post.photoCount,
              separatorBuilder: (_, _) => SizedBox(width: 8.w),
              itemBuilder: (_, index) => FeedImageSlot(
                key: ValueKey('${post.id}-photo-$index'),
                width: 80.w,
                height: 107.h,
                radius: 8.r,
              ),
            ),
          ),
        ],
        SizedBox(height: 12.h),
        FeedProgramTile(program: post.program, compact: true),
        SizedBox(height: 12.h),
        Row(
          key: ValueKey('${post.id}-likes'),
          children: [
            SvgPicture.asset(
              post.isLiked
                  ? 'assets/icons/heart_filled.svg'
                  : 'assets/icons/heart_unfilled.svg',
              width: 18.r,
              height: 18.r,
              colorFilter: ColorFilter.mode(
                post.isLiked ? AppColors.error : AppColors.gray500,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(width: 6.w),
            Text(
              '${post.likeCount}',
              style: AppTypography.caption1.copyWith(color: AppColors.gray500),
            ),
          ],
        ),
      ],
    ),
  );
}
