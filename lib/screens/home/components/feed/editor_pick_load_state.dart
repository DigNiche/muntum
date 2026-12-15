import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/controllers/editor_pick_list_controller.dart';

/// Renders data-dependent loading, empty, and retry states without static skeletons.
class EditorPickLoadState extends StatelessWidget {
  const EditorPickLoadState({
    super.key,
    required this.controller,
    this.textAlign,
  });
  final EditorPickListController controller;
  final TextAlign? textAlign;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(20.r),
    child: controller.loading && !controller.hasLoaded
        ? SkeletonBlock(height: 248.h, radius: 10.r)
        : controller.error != null
        ? TextButton(
            onPressed: () => controller.load(),
            child: Text('${controller.error}\n다시 시도', textAlign: textAlign),
          )
        : Text(
            '등록된 에디터픽이 없어요.',
            style: AppTypography.body3,
            textAlign: textAlign,
          ),
  );
}
