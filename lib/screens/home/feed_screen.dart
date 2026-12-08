import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/page_header.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/data/feed_preview_data.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/curator_feed_card.dart';
import 'package:muntum/screens/home/components/feed/editor_pick_carousel.dart';
import 'package:muntum/screens/home/editor_pick_detail_screen.dart';
import 'package:muntum/screens/home/editor_pick_list_screen.dart';
import 'package:muntum/screens/home/search_screen.dart';
import 'package:muntum/services/analytics_service.dart';

/// Renders supplied feed data without fetching editor or curator content.
class FeedScreen extends StatefulWidget {
  /// Creates the feed with Figma fixtures until an API adapter supplies data.
  const FeedScreen({
    super.key,
    required this.isActive,
    this.editorPicks = FeedPreviewData.editorPicks,
    this.curatorPosts = FeedPreviewData.curatorPosts,
  });

  /// Whether the feed tab is selected.
  final bool isActive;

  /// The ordered picks, shared by carousel, list, and detail.
  final List<EditorPickData> editorPicks;

  /// The read-only curator notes.
  final List<CuratorFeedPostData> curatorPosts;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  bool _showPickList = false;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _logTabView();
  }

  @override
  void didUpdateWidget(covariant FeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) _logTabView();
  }

  void _logTabView() {
    unawaited(AnalyticsService.instance.logHomeTabView('all'));
  }

  void _openPick(EditorPickData pick) {
    // The list stays in the tab shell; the detail intentionally covers it.
    Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(builder: (_) => EditorPickDetailScreen(pick: pick)),
    );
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
              picks: widget.editorPicks,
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
                    child: ListView(
                      key: const PageStorageKey('feed-content'),
                      padding: EdgeInsets.only(bottom: 120.h),
                      children: [
                        EditorPickCarousel(
                          picks: widget.editorPicks,
                          onPickTap: _openPick,
                          onSeeAll: () => setState(() => _showPickList = true),
                        ),
                        SizedBox(height: 24.h),
                        Divider(
                          height: 8.h,
                          thickness: 8.h,
                          color: AppColors.lineNormal,
                        ),
                        for (final post in widget.curatorPosts) ...[
                          CuratorFeedCard(
                            key: ValueKey('feed-note-${post.id}'),
                            post: post,
                          ),
                          const Divider(height: 1, color: AppColors.lineNormal),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
    ),
  );
}
