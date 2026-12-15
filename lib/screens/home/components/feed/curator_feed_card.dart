import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/components/profile_avatar.dart';
import 'package:muntum/screens/home/components/feed/feed_photo_strip.dart';
import 'package:muntum/screens/home/components/feed/feed_program_tile.dart';

/// Public API content in the existing read-only curator-note layout.
class CuratorFeedCard extends StatelessWidget {
  /// Creates a card from supplied data rather than calling a service.
  const CuratorFeedCard({
    super.key,
    required this.post,
    this.onNoteTap,
    this.onProgramTap,
  });

  /// The server's text, author, images and viewer like state.
  final CuratorFeedPostData post;
  final VoidCallback? onNoteTap;
  final VoidCallback? onProgramTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onNoteTap,
    child: Padding(
      padding: EdgeInsets.fromLTRB(20.w, 28.h, 20.w, 24.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProfileAvatar(
                userId: post.curatorId,
                imageUrl: post.profileImageUrl,
                role: post.authorRole,
                useCurrentUserImage: false,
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
          if (post.imageUrls.isNotEmpty) ...[
            SizedBox(height: 16.h),
            FeedPhotoStrip(postId: post.id, imageUrls: post.imageUrls),
          ],
          SizedBox(height: 12.h),
          FeedProgramTile(
            program: post.program,
            compact: true,
            onTap: onProgramTap,
          ),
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
                style: AppTypography.caption1.copyWith(
                  color: AppColors.gray500,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
