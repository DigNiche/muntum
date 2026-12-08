import 'dart:math' as math;
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_card.dart';

/// Horizontal covers followed by the full-list entry point.
class EditorPickCarousel extends StatelessWidget {
  /// Creates a carousel from data supplied by the containing screen.
  const EditorPickCarousel({
    super.key,
    required this.picks,
    required this.onPickTap,
    required this.onSeeAll,
  });

  /// The ordered covers to render.
  final List<EditorPickData> picks;

  /// The selected cover's action.
  final ValueChanged<EditorPickData> onPickTap;

  /// The full-list action.
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final width = math.min(330.w, 520.0);
    return SizedBox(
      height: width * 248 / 330,
      child: ListView.separated(
        key: const PageStorageKey('feed-editor-picks'),
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 20.w),
        itemCount: picks.length + 1,
        separatorBuilder: (_, _) => SizedBox(width: 16.w),
        itemBuilder: (context, index) {
          if (index < picks.length) {
            final pick = picks[index];
            return SizedBox(
              width: width,
              child: EditorPickCard(
                key: ValueKey('feed-pick-${pick.id}'),
                pick: pick,
                onTap: () => onPickTap(pick),
              ),
            );
          }
          return SizedBox(
            width: 160.w,
            child: Semantics(
              button: true,
              child: GestureDetector(
                key: const ValueKey('editor-picks-see-all'),
                behavior: HitTestBehavior.opaque,
                onTap: onSeeAll,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 48.r,
                      height: 48.r,
                      decoration: const BoxDecoration(
                        color: AppColors.gray100,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: SvgPicture.asset(
                        'assets/icons/curator_note_next_arrow.svg',
                        width: 16.r,
                        height: 16.r,
                        colorFilter: const ColorFilter.mode(
                          AppColors.gray700,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      '에디터픽 전체보기',
                      style: AppTypography.body3.copyWith(
                        color: AppColors.gray700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
