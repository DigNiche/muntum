import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/svg.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/screens/home/components/searchbar.dart';
import 'package:muntum/utils/tablet_text_layout.dart';

enum AppBarCenterType { text, searchbar, none }

class AppBarWidget extends StatelessWidget {
  final String? leadingIcon;
  final Widget? trailing;
  final AppBarCenterType centerType;
  final String center;
  final VoidCallback? onLeadingTap;
  final VoidCallback? onTrailingTap;
  final String? trailingTooltip;
  final TextEditingController? searchController;
  final ValueChanged<String>? onSearchSubmitted;
  final VoidCallback? onClear;
  final List<String> selectedKeywords;
  final ValueChanged<String>? onKeywordDeleted;
  final VoidCallback? onSearchTap;
  final Color? leadingColor;
  final bool searchAutofocus;
  final String searchHintText;

  const AppBarWidget({
    super.key,
    this.trailing,
    required this.centerType,
    this.leadingIcon,
    this.center = '',
    this.onLeadingTap,
    this.onTrailingTap,
    this.trailingTooltip,
    this.searchController,
    this.onSearchSubmitted,
    this.onClear,
    this.selectedKeywords = const [],
    this.onKeywordDeleted,
    this.onSearchTap,
    this.leadingColor,
    this.searchAutofocus = false,
    this.searchHintText = '새로운 곳을 발견해보세요.',
  });

  @override
  Widget build(BuildContext context) {
    final isSearchBar = centerType == AppBarCenterType.searchbar;
    final height = isSearchBar
        ? TabletTextLayout.atLeast(
            context,
            64.h,
            selectedKeywords.isEmpty
                ? TabletTextLayout.lineHeight(
                        context,
                        searchController?.text ?? '',
                        AppTypography.body2,
                      ) +
                      36.h +
                      // Reserve the input decorator's internal line/cursor room.
                      8.r
                : TabletTextLayout.lineHeight(
                        context,
                        '키워드',
                        AppTypography.button3,
                      ) +
                      28.h,
          )
        : 64.h;
    return Container(
      height: height,
      padding: EdgeInsets.symmetric(vertical: 6.h, horizontal: 20.w),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: isSearchBar ? _buildSearchLayout() : _buildStandardLayout(),
          ),
          if (leadingIcon != null && onLeadingTap != null)
            Positioned(
              left: -20.w,
              top: -6.h,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onLeadingTap,
                child: SizedBox(width: 64.w, height: height),
              ),
            ),
          if (!isSearchBar && trailing != null && onTrailingTap != null)
            Positioned(
              right: -20.w,
              top: -6.h,
              child: Tooltip(
                message: trailingTooltip ?? '',
                child: Semantics(
                  button: true,
                  label: trailingTooltip,
                  child: GestureDetector(
                    key: const ValueKey('app-bar-trailing-hit-target'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onTrailingTap,
                    child: SizedBox(width: 64.w, height: height),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSearchLayout() {
    return Row(
      children: [
        _buildLeading(),
        SizedBox(width: 16.w),
        Expanded(
          child: SearchBarWidget(
            controller: searchController!,
            onSubmitted: onSearchSubmitted,
            onClear: onClear,
            selectedKeywords: selectedKeywords,
            onKeywordDeleted: onKeywordDeleted,
            onTap: onSearchTap,
            autofocus: searchAutofocus,
            hintText: searchHintText,
          ),
        ),
      ],
    );
  }

  Widget _buildStandardLayout() {
    return NavigationToolbar(
      leading: _buildLeading(),
      middle: centerType == AppBarCenterType.text
          ? Text(
              center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.title4.copyWith(color: AppColors.gray900),
            )
          : null,
      trailing: trailing ?? SizedBox(width: 24.w, height: 24.h),
      centerMiddle: true,
      middleSpacing: 16.w,
    );
  }

  Widget _buildLeading() {
    if (leadingIcon == null) {
      return SizedBox(width: 24.w, height: 24.h);
    }

    return SizedBox(
      width: 24.w,
      height: 24.h,
      child: SvgPicture.asset(
        'assets/icons/$leadingIcon',
        width: 10.w,
        height: 18.h,
        colorFilter: ColorFilter.mode(
          leadingColor ?? AppColors.gray900,
          BlendMode.srcIn,
        ),
      ),
    );
  }
}
