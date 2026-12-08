import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/colors.dart';

/// Reserves an image's geometry without an image, request, or loading animation.
class FeedImageSlot extends StatelessWidget {
  /// Creates a permanently empty image area, not a loading state.
  const FeedImageSlot({
    super.key,
    this.width,
    this.height,
    this.radius = 0,
    this.color = AppColors.gray100,
  });

  /// The reserved width, or the parent's width when omitted.
  final double? width;

  /// The reserved height, or the parent's height when omitted.
  final double? height;

  /// The corner radius of the reserved area.
  final double radius;

  /// The static background behind overlaid text, if any.
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}
