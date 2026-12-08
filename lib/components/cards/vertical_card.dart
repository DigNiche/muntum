import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/animated_scrap_icon.dart';
import 'package:muntum/components/program_curator_badge.dart';
import 'package:muntum/components/program_ended_badge.dart';
import 'package:muntum/components/program_ended_overlay.dart';
import 'package:muntum/constants/border_radius.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/screens/program_detail/program_detail_screen.dart';
import 'package:muntum/stores/program_scrap_store.dart';
import 'package:muntum/utils/program_scrap.dart';

class VerticalCard extends StatelessWidget {
  final ProgramModel program;
  final double? width;
  final String entrySource;
  final bool showEndedState;

  const VerticalCard({
    super.key,
    required this.program,
    this.width,
    this.entrySource = 'unknown',
    this.showEndedState = false,
  });

  @override
  Widget build(BuildContext context) {
    final cardWidth = width ?? 160.w;
    final isEnded = showEndedState && program.isEnded;
    return SizedBox(
      width: cardWidth,
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ProgramDetailScreen(
                program: program,
                entrySource: entrySource,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppBorderRadius.radius_8),
              child: Stack(
                children: [
                  SizedBox(
                    height: 213.h,
                    width: cardWidth,
                    child: program.images.isEmpty
                        ? const ColoredBox(color: Color(0xffD1F3FD))
                        : program.images.first,
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 80.h,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x4D000000), Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                  if (isEnded)
                    const Positioned.fill(child: ProgramEndedOverlay()),
                  if (isEnded)
                    Positioned(
                      left: 8.w,
                      top: 10.h,
                      child: const ProgramEndedBadge(),
                    ),
                  if (program.hasCurator)
                    Positioned(
                      left: 8.w,
                      bottom: 8.h,
                      child: const ProgramCuratorBadge(),
                    ),
                  // 스크랩 아이콘
                  Positioned(
                    right: 8.w,
                    top: 10.h,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => toggleProgramScrap(
                        context,
                        program,
                        entrySource: entrySource,
                      ),
                      child: ListenableBuilder(
                        listenable: ProgramScrapStore.instance,
                        builder: (context, _) {
                          final isBookmarked = ProgramScrapStore.instance
                              .isScrapped(program);
                          return SizedBox(
                            width: 24.w,
                            height: 24.h,
                            child: AnimatedScrapIcon(
                              isScrapped: isBookmarked,
                              size: 24,
                              activeColor: AppColors.primary400,
                              inactiveColor: AppColors.white,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 12.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 4.0.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    program.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.headline1.copyWith(
                      color: isEnded ? AppColors.gray800 : AppColors.gray900,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    program.locationName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption1.copyWith(
                      color: isEnded ? AppColors.gray500 : AppColors.gray700,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    program.cardDateText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption1.copyWith(
                      color: isEnded ? AppColors.gray500 : AppColors.gray700,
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
}
