import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/screens/mypage/curator/curation_action_sheet.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_manage_card.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_manage_toolbar.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_edit_screen.dart';
import 'package:muntum/utils/app_toast.dart';

class EditorPickManageScreen extends StatelessWidget {
  const EditorPickManageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      floatingActionButton: SizedBox.square(
        dimension: 48.w,
        child: FloatingActionButton(
          heroTag: 'editor-pick-manage-create',
          tooltip: '에디터픽 추가',
          backgroundColor: AppColors.gray900,
          foregroundColor: AppColors.white,
          shape: const CircleBorder(),
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(builder: (_) => const EditorPickEditScreen()),
          ),
          child: Icon(Icons.add, size: 24.r),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ColoredBox(
              color: AppColors.white,
              child: Column(
                children: [
                  AppBarWidget(
                    centerType: AppBarCenterType.text,
                    center: '에디터픽 관리',
                    leadingIcon: 'arrow_left.svg',
                    onLeadingTap: () => Navigator.maybePop(context),
                    trailing: IconButton(
                      tooltip: '에디터픽 검색',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      icon: Icon(
                        Icons.search,
                        color: AppColors.gray900,
                        size: 24.r,
                      ),
                      onPressed: () =>
                          showAppToast(context, '에디터픽 검색은 준비 중이에요.'),
                    ),
                  ),
                  EditorPickManageToolbar(
                    onSortTap: () => showAppToast(context, '정렬 기능은 준비 중이에요.'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ColoredBox(
                color: AppColors.backgroundNormal,
                child: ListView.separated(
                  padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 96.h),
                  itemCount: _previewItems.length + 1,
                  separatorBuilder: (_, _) => SizedBox(height: 12.h),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Text(
                        '${_previewItems.length}개',
                        style: AppTypography.body3.copyWith(
                          color: AppColors.gray600,
                        ),
                      );
                    }
                    final item = _previewItems[index - 1];
                    return EditorPickManageCard(
                      title: item.title,
                      programCount: item.programCount,
                      onMoreTap: () async {
                        // Preview the existing native menu without editing data.
                        await showCurationActionSheet(context);
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// UI-only fixtures. Replace with editor-pick summaries when the API is ready.
const _previewItems = <({String title, int? programCount})>[
  (title: '복잡한건 다음에 볼게요\n편하게 보기 좋은 전시', programCount: 3),
  (title: '타이틀명', programCount: null),
  (title: '타이틀명', programCount: null),
  (title: '타이틀명', programCount: null),
  (title: '타이틀명', programCount: null),
  (title: '타이틀명', programCount: null),
  (title: '타이틀명', programCount: null),
];
