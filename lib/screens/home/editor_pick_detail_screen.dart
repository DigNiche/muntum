import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/feed_image_slot.dart';
import 'package:muntum/screens/home/components/feed/feed_program_tile.dart';

/// A full-screen editor-pick detail without the tab bar or content requests.
class EditorPickDetailScreen extends StatelessWidget {
  /// Creates a detail for the actual selected pick.
  const EditorPickDetailScreen({super.key, required this.pick});

  /// The selected cover and its supplied detail content.
  final EditorPickData pick;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          key: PageStorageKey('editor-pick-detail-${pick.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  const AspectRatio(
                    aspectRatio: 390 / 242,
                    child: FeedImageSlot(),
                  ),
                  AppBarWidget(
                    centerType: AppBarCenterType.none,
                    leadingIcon: 'arrow_left.svg',
                    onLeadingTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 690),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 40.h, 20.w, 40.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pick.detailTitle ?? pick.title,
                          style: AppTypography.title2.copyWith(
                            color: AppColors.gray900,
                          ),
                        ),
                        if (pick.description.isNotEmpty) ...[
                          SizedBox(height: 16.h),
                          Text(
                            pick.description,
                            style: AppTypography.body2.copyWith(
                              color: AppColors.gray600,
                            ),
                          ),
                        ],
                        if (pick.programs.isNotEmpty) ...[
                          SizedBox(height: 40.h),
                          for (
                            var index = 0;
                            index < pick.programs.length;
                            index++
                          ) ...[
                            if (index > 0) SizedBox(height: 20.h),
                            FeedProgramTile(program: pick.programs[index]),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
