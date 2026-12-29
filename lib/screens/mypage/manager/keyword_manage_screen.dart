import 'dart:async';
import 'package:muntum/components/app_refresh_indicator.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/app_toast_content.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/keyword_model.dart';
import 'package:muntum/screens/mypage/manager/components/keyword_edit_sheet.dart';
import 'package:muntum/screens/mypage/manager/components/keyword_manage_card.dart';
import 'package:muntum/screens/mypage/manager/program_manage_screen.dart';
import 'package:muntum/services/keyword_service.dart';
import 'package:muntum/stores/auth_state.dart';

/// The administrator's keyword list, local search, and confirmed editor actions.
class KeywordManageScreen extends StatefulWidget {
  /// Creates management UI using the app service or a test data source.
  const KeywordManageScreen({super.key, this.service});

  /// The injected source; normal navigation uses the authenticated API client.
  final KeywordService? service;

  @override
  State<KeywordManageScreen> createState() => _KeywordManageScreenState();
}

class _KeywordManageScreenState extends State<KeywordManageScreen> {
  late final KeywordService _service;
  final _searchController = TextEditingController();
  final _counts = <String, Future<int>>{};
  List<KeywordModel> _keywords = [];
  bool _loading = false;
  bool _hasLoaded = false;
  bool _searching = false;
  bool _editorOpen = false;
  bool _hadAccess = false;
  String? _sessionUserId;
  String? _error;
  int _requestId = 0;
  Timer? _toastTimer;
  String? _toastMessage;
  bool _toastShowIcon = true;

  bool get _authorized =>
      AuthState.instance.isLoggedIn && AuthState.instance.isAdmin;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? KeywordService();
    _searchController.addListener(_searchChanged);
    AuthState.instance.addListener(_authChanged);
    _authChanged();
  }

  void _searchChanged() {
    if (mounted) setState(() {});
  }

  void _authChanged() {
    if (!mounted) return;
    final userId = AuthState.instance.userId;
    if (_hadAccess == _authorized && _sessionUserId == userId) return;
    _requestId++;
    _toastTimer?.cancel();
    setState(() {
      _hadAccess = _authorized;
      _sessionUserId = userId;
      _counts.clear();
      _keywords = [];
      _error = null;
      _loading = false;
      _hasLoaded = false;
      _toastMessage = null;
    });
    if (_authorized) _load();
  }

  Future<void> _load() async {
    if (!_authorized) return;
    final requestId = ++_requestId;
    final userId = _sessionUserId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final keywords = await _service.fetchAllManagementKeywords();
      if (!mounted ||
          requestId != _requestId ||
          !_authorized ||
          userId != _sessionUserId) {
        return;
      }
      setState(() {
        _counts.clear();
        _keywords = keywords;
      });
    } catch (error) {
      if (mounted && requestId == _requestId && _authorized) {
        setState(
          () => _error = error is ApiException
              ? error.message
              : '키워드 목록을 불러오지 못했어요.',
        );
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() {
          _loading = false;
          _hasLoaded = true;
        });
      }
    }
  }

  // Cards are built lazily. Only fetch a single record to read the page total.
  Future<int> _count(String id) => _counts.putIfAbsent(id, () async {
    final result = await _service.fetchKeywordPrograms(id, size: 1);
    return result.totalElements;
  });

  Future<void> _openPrograms(KeywordModel keyword) async {
    if (!_authorized || _editorOpen) return;
    final userId = _sessionUserId;
    FocusScope.of(context).unfocus();
    var changed = false;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ListenableBuilder(
          listenable: AuthState.instance,
          builder: (_, _) {
            if (!_authorized || AuthState.instance.userId != userId) {
              return Scaffold(
                appBar: AppBar(),
                body: const Center(child: Text('관리자 권한이 필요해요.')),
              );
            }
            return ProgramManageScreen(
              keyword: keyword,
              keywordService: _service,
              onProgramsChanged: () => changed = true,
            );
          },
        ),
      ),
    );
    if (!mounted || !_authorized || userId != _sessionUserId) return;
    setState(() {
      if (changed) {
        _counts.clear();
      } else {
        _counts.remove(keyword.id);
      }
    });
  }

  Future<void> _openEditor([KeywordModel? keyword]) async {
    if (_editorOpen || !_authorized) return;
    final userId = _sessionUserId;
    setState(() => _editorOpen = true);
    FocusScope.of(context).unfocus();
    final result = await showKeywordEditSheet(
      context,
      service: _service,
      keyword: keyword,
    );
    if (!mounted) return;
    setState(() => _editorOpen = false);
    if (result == null || !_authorized || userId != _sessionUserId) return;
    // Invalidate an older refresh so it cannot undo a confirmed mutation.
    _requestId++;
    setState(() {
      _loading = false;
      _error = null;
      final index = _keywords.indexWhere(
        (item) => item.id == result.keyword.id,
      );
      if (result.action == KeywordEditAction.deleted) {
        _counts.remove(result.keyword.id);
        _keywords.removeWhere((item) => item.id == result.keyword.id);
      } else if (index >= 0) {
        _keywords[index] = result.keyword;
      } else {
        _keywords.add(result.keyword);
      }
    });
    final message = switch (result.action) {
      KeywordEditAction.created => '키워드가 추가되었습니다.',
      KeywordEditAction.updated => '키워드가 수정되었습니다.',
      KeywordEditAction.deleted => '키워드가 삭제되었습니다.',
    };
    _showToast(message, showIcon: result.action != KeywordEditAction.deleted);
  }

  void _showToast(String message, {required bool showIcon}) {
    _toastTimer?.cancel();
    setState(() {
      _toastMessage = message;
      _toastShowIcon = showIcon;
    });
    _toastTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _toastMessage = null);
    });
  }

  void _back() {
    if (_searching) {
      setState(() => _searching = false);
      _searchController.clear();
      FocusScope.of(context).unfocus();
    } else {
      Navigator.maybePop(context);
    }
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _requestId++;
    AuthState.instance.removeListener(_authChanged);
    _searchController.removeListener(_searchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Widget _list(List<KeywordModel> visible) {
    if (_loading && !_hasLoaded) {
      return ListView.separated(
        padding: EdgeInsets.fromLTRB(20.w, 40.h, 20.w, 96.h),
        itemCount: 12,
        separatorBuilder: (_, _) => SizedBox(height: 10.h),
        itemBuilder: (_, _) => SkeletonBlock(height: 58.h, radius: 8.r),
      );
    }
    return AppRefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 96.h),
        children: [
          Text(
            '${visible.length}개',
            style: AppTypography.body3.copyWith(
              color: AppColors.gray600,
              height: 1.4,
            ),
          ),
          SizedBox(height: 8.h),
          if (_error != null)
            TextButton(onPressed: _load, child: Text('$_error\n다시 시도')),
          if (visible.isEmpty && _error == null)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 40.h),
              child: Text(
                _searchController.text.trim().isEmpty
                    ? '등록된 키워드가 없어요.'
                    : '검색 결과가 없어요.',
                textAlign: TextAlign.center,
                style: AppTypography.body2.copyWith(color: AppColors.gray600),
              ),
            ),
          for (var index = 0; index < visible.length; index++) ...[
            if (index > 0) SizedBox(height: 10.h),
            KeywordManageCard(
              key: ValueKey('keyword-${visible[index].id}'),
              keyword: visible[index],
              onEdit: () => _openEditor(visible[index]),
              count: () => _count(visible[index].id),
              onPrograms: () => _openPrograms(visible[index]),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_authorized) return const Scaffold(body: SizedBox.shrink());
    final query = _searchController.text.trim().toLowerCase();
    final visible = _keywords
        .where((keyword) => keyword.name.toLowerCase().contains(query))
        .toList();
    return Stack(
      fit: StackFit.expand,
      children: [
        Scaffold(
          backgroundColor: AppColors.backgroundNormal,
          resizeToAvoidBottomInset: false,
          floatingActionButton: Padding(
            padding: EdgeInsets.only(right: 4.w, bottom: 16.h),
            child: SizedBox.square(
              dimension: 48.w,
              child: FloatingActionButton(
                heroTag: 'keyword-manage-create',
                tooltip: '키워드 추가',
                backgroundColor: AppColors.gray900,
                foregroundColor: AppColors.white,
                shape: const CircleBorder(),
                onPressed: _editorOpen ? null : () => _openEditor(),
                child: Icon(Icons.add, size: 24.r),
              ),
            ),
          ),
          body: Column(
            children: [
              ColoredBox(
                key: const ValueKey('keyword-manage-header'),
                color: AppColors.white,
                child: Column(
                  children: [
                    SizedBox(height: 50.h),
                    AppBarWidget(
                      centerType: _searching
                          ? AppBarCenterType.searchbar
                          : AppBarCenterType.text,
                      center: '키워드 관리',
                      leadingIcon: 'arrow_left.svg',
                      onLeadingTap: _back,
                      searchController: _searchController,
                      searchAutofocus: true,
                      searchHintText: '키워드를 검색해주세요.',
                      onSearchSubmitted: (_) =>
                          FocusScope.of(context).unfocus(),
                      trailing: _searching
                          ? null
                          : IconButton(
                              tooltip: '키워드 검색',
                              onPressed: () =>
                                  setState(() => _searching = true),
                              icon: SvgPicture.asset(
                                'assets/icons/search.svg',
                                width: 24.r,
                                height: 24.r,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              Expanded(child: _list(visible)),
            ],
          ),
        ),
        if (_toastMessage != null)
          Positioned(
            left: 20.w,
            right: 20.w,
            bottom:
                MediaQuery.viewPaddingOf(context).bottom +
                kFloatingActionButtonMargin +
                16.h,
            child: Material(
              type: MaterialType.transparency,
              child: AbsorbPointer(
                child: Semantics(
                  liveRegion: true,
                  child: AppToastContent(
                    key: const ValueKey('keyword-toast-overlay'),
                    message: _toastMessage!,
                    showIcon: _toastShowIcon,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
