import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/app_refresh_indicator.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/controllers/editor_pick_list_controller.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_card.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_load_state.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/stores/editor_pick_store.dart';

/// The paged public list inside the feed tab's navigation shell.
class EditorPickListScreen extends StatefulWidget {
  const EditorPickListScreen({
    super.key,
    this.service,
    required this.onBack,
    required this.onPickTap,
  });
  final EditorPickService? service;
  final VoidCallback onBack;
  final ValueChanged<EditorPickData> onPickTap;
  @override
  State<EditorPickListScreen> createState() => _EditorPickListScreenState();
}

class _EditorPickListScreenState extends State<EditorPickListScreen> {
  late final EditorPickListController _picks;
  @override
  void initState() {
    super.initState();
    _picks = EditorPickListController(
      service: widget.service ?? EditorPickService(),
    );
    EditorPickStore.instance.addListener(_reload);
    _reload();
  }

  void _reload() {
    _picks.load();
  }

  @override
  void dispose() {
    EditorPickStore.instance.removeListener(_reload);
    _picks.dispose();
    super.dispose();
  }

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
            onLeadingTap: widget.onBack,
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _picks,
              builder: (_, _) {
                final picks = _picks.items;
                return AppRefreshIndicator(
                  onRefresh: () async {
                    await _picks.load(refresh: true);
                  },
                  child: picks.isEmpty
                      ? ListView(
                          children: [EditorPickLoadState(controller: _picks)],
                        )
                      : ListView.separated(
                          key: const PageStorageKey('editor-pick-full-list'),
                          padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 40.h),
                          itemCount: picks.length + (_picks.hasMore ? 1 : 0),
                          separatorBuilder: (_, _) => SizedBox(height: 20.h),
                          itemBuilder: (_, index) {
                            if (index == picks.length) {
                              return TextButton(
                                onPressed: _picks.loading
                                    ? null
                                    : () => _picks.load(more: true),
                                child: Text(
                                  _picks.error != null
                                      ? '${_picks.error}\n다시 시도'
                                      : _picks.loading
                                      ? '불러오는 중'
                                      : '더 불러오기',
                                ),
                              );
                            }
                            return Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 650,
                                ),
                                child: EditorPickCard(
                                  key: ValueKey('list-pick-${picks[index].id}'),
                                  pick: picks[index],
                                  onTap: () => widget.onPickTap(picks[index]),
                                ),
                              ),
                            );
                          },
                        ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
