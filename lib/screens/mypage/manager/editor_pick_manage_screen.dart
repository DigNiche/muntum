import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/components/app_refresh_indicator.dart';
import 'package:muntum/components/popup_widget.dart';
import 'package:muntum/components/retrying_network_image.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/controllers/editor_pick_list_controller.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_load_state.dart';
import 'package:muntum/screens/home/editor_pick_detail_screen.dart';
import 'package:muntum/screens/mypage/curator/curation_action_sheet.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_manage_card.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_manage_toolbar.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_edit_screen.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/utils/app_toast.dart';
import 'package:muntum/utils/image_upload_format.dart';

/// Restricts the server-backed editor-pick management flow to managers.
class EditorPickManageScreen extends StatefulWidget {
  const EditorPickManageScreen({
    super.key,
    this.service,
    this.programService,
    this.imagePicker,
    this.imagePreparer,
  });
  final EditorPickService? service;
  final ProgramService? programService;
  final ImagePicker? imagePicker;
  final Future<PreparedUploadImage> Function(String)? imagePreparer;
  @override
  State<EditorPickManageScreen> createState() => _EditorPickManageScreenState();
}

class _EditorPickManageScreenState extends State<EditorPickManageScreen> {
  late final EditorPickService _service;
  late final EditorPickListController _picks;
  final _search = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  bool _deleting = false;
  String? _owner;
  bool _hadAccess = false;
  bool get _authorized =>
      AuthState.instance.isLoggedIn && AuthState.instance.isAdmin;
  String? get _currentOwner =>
      AuthState.instance.userId ?? AuthState.instance.accessToken;
  @override
  void initState() {
    super.initState();
    _service = widget.service ?? EditorPickService();
    _picks = EditorPickListController(service: _service, manager: true);
    _search.addListener(_searchChanged);
    AuthState.instance.addListener(_authChanged);
    _authChanged();
  }

  void _authChanged() {
    if (_hadAccess == _authorized && _owner == _currentOwner) return;
    _hadAccess = _authorized;
    _owner = _currentOwner;
    _picks.reset();
    if (mounted) setState(() {});
    if (_authorized) _picks.load();
  }

  void _searchChanged() {
    _debounce?.cancel();
    _picks.reset();
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => _picks.searchFor(_search.text),
    );
  }

  Future<void> _openDetail(EditorPickData pick) async {
    if (!_authorized || _deleting) return;
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) => EditorPickDetailScreen(pick: pick, service: _service),
      ),
    );
  }

  Future<void> _openEditor([String? id]) async {
    if (!_authorized || _deleting) return;
    final owner = _currentOwner;
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditorPickEditScreen(
          editorPickId: id,
          editorService: _service,
          programService: widget.programService,
          imagePicker: widget.imagePicker,
          imagePreparer: widget.imagePreparer,
        ),
      ),
    );
    if (!mounted || !_authorized || owner != _currentOwner || result != true) {
      return;
    }
    showAppToast(context, id == null ? '에디터픽이 등록되었습니다.' : '에디터픽이 수정되었습니다.');
    await _picks.load();
  }

  Future<void> _actions(EditorPickData pick) async {
    if (!_authorized || _deleting) return;
    final owner = _currentOwner;
    final action = await showCurationActionSheet(context);
    if (!mounted || !_authorized || owner != _currentOwner) return;
    if (action == CurationAction.edit) {
      await _openEditor(pick.id);
    } else if (action == CurationAction.delete) {
      final confirmed = await showConfirmationPopupWidget(
        context: context,
        title: '에디터픽을 삭제할까요?',
        description: '삭제된 데이터는 복구할 수 없어요.',
        confirmText: '삭제',
        confirmColor: AppColors.error,
      );
      if (!mounted || !confirmed || !_authorized || owner != _currentOwner) {
        return;
      }
      setState(() => _deleting = true);
      try {
        await _service.delete(pick.id);
        if (!mounted || !_authorized || owner != _currentOwner) return;
        _picks.remove(pick.id);
        showAppToast(context, '에디터픽이 삭제되었습니다.', showIcon: false);
        await _picks.load();
      } catch (error) {
        if (mounted && _authorized && owner == _currentOwner) {
          showAppToast(
            context,
            error is ApiException ? error.message : '에디터픽을 삭제하지 못했어요.',
            isError: true,
          );
        }
      } finally {
        if (mounted) setState(() => _deleting = false);
      }
    }
  }

  Widget _buildList() {
    final initialLoading = !_picks.hasLoaded && _picks.error == null;
    final countStyle = AppTypography.body3.copyWith(color: AppColors.gray600);
    return AppRefreshIndicator(
      onRefresh: () => _picks.load(refresh: true),
      child: CustomScrollView(
        key: const ValueKey('editor-pick-manage-scroll'),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 12.h),
            sliver: SliverToBoxAdapter(
              child: initialLoading
                  ? ExcludeSemantics(
                      child: Stack(
                        children: [
                          Opacity(
                            opacity: 0,
                            child: Text('개수', style: countStyle),
                          ),
                          Positioned.fill(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: SkeletonBlock(width: 32.w, height: 12.sp),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Text(
                      _picks.hasLoaded ? '${_picks.total}개' : '',
                      style: countStyle,
                    ),
            ),
          ),
          if (!initialLoading && _picks.items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                key: const ValueKey('editor-pick-manage-state'),
                child: EditorPickLoadState(
                  controller: _picks,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 96.h),
              sliver: SliverList.separated(
                itemCount: initialLoading
                    ? 4
                    : _picks.items.length + (_picks.hasMore ? 1 : 0),
                separatorBuilder: (_, _) => SizedBox(height: 12.h),
                itemBuilder: (_, index) {
                  if (initialLoading) {
                    return const EditorPickManageCard.skeleton();
                  }
                  if (index == _picks.items.length) {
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
                  final item = _picks.items[index];
                  return EditorPickManageCard(
                    title: item.title,
                    programCount: item.programCount,
                    thumbnail: item.imageUrl?.isNotEmpty == true
                        ? RetryingNetworkImage(url: item.imageUrl)
                        : null,
                    onTap: () => _openDetail(item),
                    onMoreTap: () => _actions(item),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    AuthState.instance.removeListener(_authChanged);
    _debounce?.cancel();
    _search.dispose();
    _picks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.white,
    floatingActionButton: !_authorized
        ? null
        : SizedBox.square(
            dimension: 48.w,
            child: FloatingActionButton(
              heroTag: 'editor-pick-manage-create',
              tooltip: '에디터픽 추가',
              backgroundColor: AppColors.gray900,
              foregroundColor: AppColors.white,
              shape: const CircleBorder(),
              onPressed: _deleting ? null : () => _openEditor(),
              child: Icon(Icons.add, size: 24.r),
            ),
          ),
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          AppBarWidget(
            centerType: _searching
                ? AppBarCenterType.searchbar
                : AppBarCenterType.text,
            center: '에디터픽 관리',
            leadingIcon: 'arrow_left.svg',
            onLeadingTap: () {
              if (_searching) {
                setState(() => _searching = false);
                _search.clear();
              } else {
                Navigator.maybePop(context);
              }
            },
            searchController: _search,
            searchAutofocus: true,
            searchHintText: '에디터픽 제목 검색',
            onClear: _search.clear,
            onSearchSubmitted: (_) {
              _debounce?.cancel();
              _picks.searchFor(_search.text);
            },
            trailing: !_authorized
                ? null
                : IconButton(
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
                    onPressed: () => setState(() => _searching = true),
                  ),
          ),
          if (_authorized)
            EditorPickManageToolbar(
              onSortTap: () => showAppToast(context, '최신 등록순으로 표시돼요.'),
            ),
          if (_deleting) const LinearProgressIndicator(),
          Expanded(
            child: !_authorized
                ? const Center(child: Text('관리자만 이용할 수 있어요.'))
                : ColoredBox(
                    color: AppColors.backgroundNormal,
                    child: ListenableBuilder(
                      listenable: _picks,
                      builder: (_, _) => _buildList(),
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}
