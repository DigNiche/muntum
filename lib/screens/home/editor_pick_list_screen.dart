import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_card.dart';

/// The full editor-pick list inside the feed tab's existing navigation shell.
class EditorPickListScreen extends StatelessWidget {
  /// Creates a list whose navigation is owned by its parent.
  const EditorPickListScreen({
    super.key,
    required this.picks,
    required this.onBack,
    required this.onPickTap,
  });

  /// The same ordered data used by the carousel.
  final List<EditorPickData> picks;

  /// The action returning to the feed while retaining bottom navigation.
  final VoidCallback onBack;

  /// The action opening the selected pick's detail.
  final ValueChanged<EditorPickData> onPickTap;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.white,
    child: SafeArea(
      bottom: false,
      child: Column(
        children: [
          AppBarWidget(
            centerType: AppBarCenterType.text,
            center: '에디터픽',
            leadingIcon: 'arrow_left.svg',
            onLeadingTap: onBack,
          ),
          Expanded(
            child: ListView.separated(
              key: const PageStorageKey('editor-pick-full-list'),
              padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 40.h),
              itemCount: picks.length,
              separatorBuilder: (_, _) => SizedBox(height: 20.h),
              itemBuilder: (_, index) => Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 650),
                  child: EditorPickCard(
                    key: ValueKey('list-pick-${picks[index].id}'),
                    pick: picks[index],
                    onTap: () => onPickTap(picks[index]),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
