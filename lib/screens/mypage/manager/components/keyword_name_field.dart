import 'dart:math' as math;
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/utils/tablet_text_layout.dart';

/// The light-surface keyword input; existing login fields use a dark surface.
class KeywordNameField extends StatelessWidget {
  /// Creates a name input with a 48-point minimum and focus/clear/error states.
  const KeywordNameField({
    super.key,
    required this.controller,
    required this.focusNode,
    this.error,
    this.readOnly = false,
  });

  /// The draft name owned by the sheet.
  final TextEditingController controller;

  /// The keyboard focus owned by the sheet.
  final FocusNode focusNode;

  /// The validation or API error displayed below the input.
  final String? error;

  /// Whether an in-flight save prevents editing the draft.
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final fieldHeight = math.max(
      48.h,
      TabletTextLayout.lineHeight(context, '가', AppTypography.body1) + 16.h,
    );
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: fieldHeight,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: true,
              readOnly: readOnly,
              textInputAction: TextInputAction.done,
              textAlignVertical: TextAlignVertical.center,
              cursorColor: AppColors.gray900,
              style: AppTypography.body1.copyWith(color: AppColors.gray900),
              decoration: InputDecoration(
                constraints: BoxConstraints(minHeight: fieldHeight),
                isDense: true,
                hintText: '키워드를 입력해주세요.',
                hintStyle: AppTypography.body1.copyWith(
                  color: AppColors.gray400,
                ),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 16.w,
                  vertical: 0,
                ),
                suffixIconConstraints: BoxConstraints.tightFor(
                  width: 44.w,
                  height: fieldHeight,
                ),
                suffixIcon: value.text.isEmpty
                    ? SizedBox(width: 44.w, height: fieldHeight)
                    : IconButton(
                        tooltip: '입력 지우기',
                        onPressed: readOnly
                            ? null
                            : () {
                                controller.clear();
                                focusNode.requestFocus();
                              },
                        icon: SvgPicture.asset(
                          'assets/icons/circle_close.svg',
                          width: 18.r,
                          height: 18.r,
                          colorFilter: const ColorFilter.mode(
                            AppColors.gray400,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.r),
                  borderSide: BorderSide(
                    color: error == null
                        ? AppColors.lineStrong
                        : AppColors.error,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.r),
                  borderSide: BorderSide(
                    color: error == null
                        ? AppColors.primary400
                        : AppColors.error,
                    width: 2.w,
                  ),
                ),
              ),
            ),
          ),
          if (error != null) ...[
            SizedBox(height: 8.h),
            Text(
              error!,
              style: AppTypography.caption1.copyWith(color: AppColors.error),
            ),
          ],
        ],
      ),
    );
  }
}
