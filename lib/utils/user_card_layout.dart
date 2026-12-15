import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/constants/typography.dart';

class UserCardLayout {
  static double height(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final title = AppTypography.headline3;
    final subtitle = AppTypography.caption2;
    final textHeight =
        scaler.scale(title.fontSize!) * title.height! +
        4.h +
        scaler.scale(subtitle.fontSize!) * subtitle.height!;
    return math.max(82.h, math.max(40.r, textHeight) + 24.h);
  }
}
