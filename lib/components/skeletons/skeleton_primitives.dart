import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/content_skeleton.dart';

// The line box follows the same typography and accessibility scale as live text.
class SkeletonTextLine extends StatelessWidget {
  const SkeletonTextLine({super.key, required this.style, this.fraction = .7});
  final TextStyle style;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    return SizedBox(
      height: size * (style.height ?? 1.4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: fraction,
          child: SkeletonBlock(height: size * .75, radius: 3.r),
        ),
      ),
    );
  }
}

class SkeletonPage extends StatelessWidget {
  const SkeletonPage({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  @override
  Widget build(BuildContext context) => Semantics(
    label: '콘텐츠 불러오는 중',
    child: SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding ?? EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 32.h),
      child: child,
    ),
  );
}
