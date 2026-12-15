import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/app_toast_content.dart';

void showAppToast(
  BuildContext context,
  String message, {
  bool isError = false,
  bool showIcon = true,
  int maxLines = 2,
  Duration duration = const Duration(seconds: 2),
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.h),
        padding: EdgeInsets.zero,
        duration: duration,
        content: AppToastContent(
          message: message,
          isError: isError,
          showIcon: showIcon,
          maxLines: maxLines,
        ),
      ),
    );
}
