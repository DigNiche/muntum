import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/app_refresh_indicator.dart';
import 'package:muntum/components/page_header.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/controllers/editor_pick_list_controller.dart';
import 'package:muntum/controllers/curation_feed_controller.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/curator_feed_card.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_carousel.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_load_state.dart';
import 'package:muntum/screens/home/editor_pick_detail_screen.dart';
import 'package:muntum/screens/home/editor_pick_list_screen.dart';
import 'package:muntum/screens/home/search_screen.dart';
import 'package:muntum/screens/program_detail/components/program_curations_section.dart';
import 'package:muntum/screens/program_detail/program_detail_screen.dart';
import 'package:muntum/services/analytics_service.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/services/curation_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/stores/editor_pick_store.dart';

/// Loads editor picks and public curator notes from their paginated APIs.
class FeedScreen extends StatefulWidget {
  const FeedScreen({
    super.key,
    required this.isActive,
    this.service,
    this.curationService,
  });
  final bool isActive;
  final EditorPickService? service;

  final CurationService? curationService;
  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  bool _showPickList = false;
  bool _dirty = false;
  late final EditorPickService _service;
  late final EditorPickListController _picks;
  late final CurationFeedController _notes;
  late final CurationService _curationService;
  late Object _viewer;
  Object get _currentViewer => (
    AuthState.instance.isLoggedIn,
    AuthState.instance.userId ?? AuthState.instance.accessToken,
    AuthState.instance.role,
  );
  @override
  void initState() {
    super.initState();
    _service = widget.service ?? EditorPickService();
    _picks = EditorPickListController(service: _service, pageSize: 5);
    _curationService = widget.curationService ?? CurationService();
    _notes = CurationFeedController(service: _curationService);
    _viewer = _currentViewer;
    AuthState.instance.addListener(_authChanged);
    EditorPickStore.instance.addListener(_changed);
    if (widget.isActive) _activate();
  }

  @override
  void didUpdateWidget(covariant FeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) _activate();
  }

  void _activate() {
    unawaited(AnalyticsService.instance.logHomeTabView('all'));
    if ((!_picks.hasLoaded && !_picks.loading) || _dirty) {
      _dirty = false;
      unawaited(_picks.load());
    }
    if (!_notes.hasLoaded && !_notes.loading) unawaited(_notes.load());
  }

  void _authChanged() {
    if (_viewer == _currentViewer) return;
    _viewer = _currentViewer;
    _notes.reset();
    if (widget.isActive) _activate();
  }

  void _changed() {
    _dirty = true;
    if (widget.isActive) _activate();
  }

  Future<void> _refresh() async {
    await Future.wait([_picks.load(refresh: true), _notes.load(refresh: true)]);
  }

  void _openPick(EditorPickData pick) =>
      Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(
          builder: (_) => EditorPickDetailScreen(pick: pick, service: _service),
        ),
      );

  void _openProgram(FeedProgramData linkedProgram) {
    final program = linkedProgram.source;
    if (program == null || program.id.isEmpty) return;
    Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            ProgramDetailScreen(program: program, entrySource: 'feed_curation'),
      ),
    );
  }

  Future<void> _openNote(CuratorFeedPostData post) async {
    final program = post.program.source;
    if (post.id.isEmpty || program == null || program.id.isEmpty) return;
    await Navigator.of(context, rootNavigator: true).push<String>(
      MaterialPageRoute(
        builder: (_) => PublicCurationDetailScreen(
          programId: program.id,
          programTitle: program.title,
          summary: post.source,
          service: _curationService,
          showLikeBar: true,
          onProgramTap: () => _openProgram(post.program),
        ),
      ),
    );
    if (!mounted || !widget.isActive) return;
    try {
      // Returning can follow a like, edit or deletion; retain visible rows while
      // re-reading the feed, including all pages already loaded by this viewer.
      await _notes.load(refresh: true);
    } catch (_) {
      // The controller publishes the error without discarding visible notes.
    }
  }

  @override
  void dispose() {
    EditorPickStore.instance.removeListener(_changed);
    AuthState.instance.removeListener(_authChanged);
    _picks.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !widget.isActive || !_showPickList,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && widget.isActive && _showPickList) {
        setState(() => _showPickList = false);
      }
    },
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: _showPickList
          ? EditorPickListScreen(
              service: _service,
              onBack: () => setState(() => _showPickList = false),
              onPickTap: _openPick,
            )
          : ColoredBox(
              color: AppColors.white,
              child: Column(
                children: [
                  SizedBox(height: MediaQuery.paddingOf(context).top),
                  PageHeader(
                    title: Text(
                      '피드',
                      style: AppTypography.title2.copyWith(
                        color: AppColors.gray900,
                      ),
                    ),
                    icon: Semantics(
                      button: true,
                      label: '검색',
                      child: GestureDetector(
                        onTap: () => Navigator.of(context, rootNavigator: true)
                            .push<void>(
                              MaterialPageRoute(
                                builder: (_) => const SearchScreen(),
                              ),
                            ),
                        child: SvgPicture.asset(
                          'assets/icons/search.svg',
                          width: 24.w,
                          height: 24.w,
                          colorFilter: const ColorFilter.mode(
                            AppColors.gray900,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: Listenable.merge([_picks, _notes]),
                      builder: (_, _) {
                        final picks = _picks.items;
                        final showEditorPicks =
                            picks.isNotEmpty || !_picks.hasLoaded;
                        return AppRefreshIndicator(
                          onRefresh: _refresh,
                          child: ListView(
                            key: const PageStorageKey('feed-content'),
                            padding: EdgeInsets.only(bottom: 87.h),
                            children: [
                              if (showEditorPicks)
                                Column(
                                  key: const ValueKey(
                                    'feed-editor-pick-section',
                                  ),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (picks.isEmpty)
                                      EditorPickLoadState(controller: _picks)
                                    else
                                      EditorPickCarousel(
                                        picks: picks,
                                        onPickTap: _openPick,
                                        onSeeAll: () => setState(
                                          () => _showPickList = true,
                                        ),
                                      ),
                                    SizedBox(height: 24.h),
                                    Divider(
                                      height: 8.h,
                                      thickness: 8.h,
                                      color: AppColors.lineNormal,
                                    ),
                                  ],
                                ),
                              for (final post in _notes.items) ...[
                                CuratorFeedCard(
                                  key: ValueKey('feed-note-${post.id}'),
                                  post: post,
                                  service: _curationService,
                                  onNoteTap: () => _openNote(post),
                                  onProgramTap: () =>
                                      _openProgram(post.program),
                                ),
                                const Divider(
                                  height: 1,
                                  color: AppColors.lineNormal,
                                ),
                              ],
                              if (_notes.items.isEmpty ||
                                  _notes.hasMore ||
                                  _notes.error != null)
                                _CurationFeedState(controller: _notes),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
    ),
  );
}

class _CurationFeedState extends StatelessWidget {
  const _CurationFeedState({required this.controller});
  final CurationFeedController controller;

  @override
  Widget build(BuildContext context) {
    if (!controller.hasLoaded && controller.loading) {
      return Padding(
        key: const ValueKey('curation-feed-loading'),
        padding: EdgeInsets.all(20.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SkeletonBlock(width: 40.r, height: 40.r, radius: 999),
                SizedBox(width: 12.w),
                SkeletonBlock(width: 100.w, height: 16.h),
              ],
            ),
            SizedBox(height: 20.h),
            SkeletonBlock(height: 21.h),
            SizedBox(height: 8.h),
            for (var line = 0; line < 4; line++) ...[
              SkeletonBlock(height: 18.h),
              SizedBox(height: 6.h),
            ],
            SizedBox(height: 12.h),
            SkeletonBlock(height: 67.h),
          ],
        ),
      );
    }
    if (controller.error != null || controller.hasMore) {
      return Padding(
        padding: EdgeInsets.all(20.r),
        child: TextButton(
          key: const ValueKey('curation-feed-more'),
          onPressed: controller.loading
              ? null
              : controller.error != null
              ? controller.retry
              : () => controller.load(more: true),
          child: Text(
            controller.error != null
                ? '${controller.error}\n다시 시도'
                : controller.loading
                ? '불러오는 중'
                : '더 불러오기',
          ),
        ),
      );
    }
    return Padding(
      key: const ValueKey('curation-feed-empty'),
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 48.h),
      child: Center(
        child: Text(
          '아직 공개된 큐레이션 노트가 없어요.',
          style: AppTypography.body3.copyWith(color: AppColors.gray600),
        ),
      ),
    );
  }
}
