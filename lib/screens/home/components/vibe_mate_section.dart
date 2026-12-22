import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/cards/map_horizontal_card.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/models/vibe_mate_recommendations.dart';
import 'package:muntum/screens/home/components/section_header.dart';
import 'package:muntum/screens/home/components/two_row_horizontal_card_carousel.dart';
import 'package:muntum/screens/home/components/vibe_mate_keyword_prompt.dart';
import 'package:muntum/screens/mypage/audience/keyword_change_screen.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/stores/user_preference_store.dart';

/// Shows similar users' scrapped programs only for the current signed-in user.
class VibeMateSection extends StatefulWidget {
  const VibeMateSection({
    super.key,
    required this.service,
    required this.isActive,
    this.keywordEditorBuilder,
  });

  final ProgramService service;
  final bool isActive;
  final WidgetBuilder? keywordEditorBuilder;

  @override
  State<VibeMateSection> createState() => VibeMateSectionState();
}

class VibeMateSectionState extends State<VibeMateSection> {
  VibeMateRecommendations? _data;
  Object? _error;
  String? _owner;
  int _requestVersion = 0;
  bool _openingKeywords = false;

  String? get _currentOwner {
    final auth = AuthState.instance;
    return auth.isLoggedIn ? auth.userId ?? auth.accessToken : null;
  }

  @override
  void initState() {
    super.initState();
    _owner = _currentOwner;
    AuthState.instance.addListener(_handleAuthChange);
    UserPreferenceStore.instance.addListener(_reload);
    if (_owner != null && widget.isActive) _reload();
  }

  @override
  void didUpdateWidget(covariant VibeMateSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) _reload();
  }

  @override
  void dispose() {
    AuthState.instance.removeListener(_handleAuthChange);
    UserPreferenceStore.instance.removeListener(_reload);
    _requestVersion++;
    super.dispose();
  }

  void _handleAuthChange() {
    if (_owner == _currentOwner) return;
    _requestVersion++;
    setState(() {
      _owner = _currentOwner;
      // Never retain another account's cards, even while its request finishes.
      _data = null;
      _error = null;
    });
    if (_owner != null && widget.isActive) _reload();
  }

  bool _canPublish(int version, String owner) =>
      mounted && version == _requestVersion && owner == _currentOwner;

  void _reload() {
    if (_currentOwner == null || !widget.isActive) return;
    final owner = _currentOwner!;
    final version = ++_requestVersion;
    setState(() => _error = null);
    unawaited(() async {
      try {
        final result = await widget.service.fetchVibeMateRecommendations();
        if (!_canPublish(version, owner)) return;
        setState(() => _data = result);
      } catch (error) {
        if (!_canPublish(version, owner)) return;
        setState(() => _error = error);
      }
    }());
  }

  /// Stages a refresh so the parent can publish every section together.
  Future<VoidCallback> prepareRefresh() async {
    final owner = _currentOwner;
    if (owner == null) return () {};
    final version = ++_requestVersion;
    final result = await widget.service.fetchVibeMateRecommendations();
    return () {
      if (!_canPublish(version, owner)) return;
      setState(() {
        _data = result;
        _error = null;
      });
    };
  }

  Future<void> _openKeywordEditor() async {
    if (_currentOwner == null || _openingKeywords) return;
    _openingKeywords = true;
    try {
      await Navigator.of(context, rootNavigator: true).push<bool>(
        MaterialPageRoute(
          builder:
              widget.keywordEditorBuilder ??
              (_) => const KeywordChangeScreen(
                initiallyEditing: true,
                popAfterSave: true,
              ),
        ),
      );
      // KeywordChangeScreen publishes saved preferences through the shared store.
      // Its listener reloads recommendations without issuing a duplicate request here.
    } finally {
      _openingKeywords = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_currentOwner == null) return const SizedBox.shrink();
    final data = _data;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader1(
          text: '💘 취향이 비슷한 사용자의 스크랩',
          buttonName: '',
          wrapTitle: true,
        ),
        SizedBox(height: 8.h),
        if (data != null && data.programs.content.isEmpty)
          VibeMateKeywordPrompt(onAddKeywords: _openKeywordEditor)
        else if (data != null &&
            (data.programs.content.length == 1 ||
                UserPreferenceStore.instance.selectedKeywords.length == 1)) ...[
          LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final program in data.programs.content)
                    SizedBox(
                      width: constraints.maxWidth,
                      child: Padding(
                        padding: EdgeInsets.only(left: 20.w, right: 40.w),
                        child: MapHorizontalCard(
                          program: program,
                          entrySource: 'explore_vibe_mate',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(height: 20.h),
          VibeMateKeywordBanner(onAddKeywords: _openKeywordEditor),
        ] else if (data != null)
          TwoRowHorizontalCardCarousel(
            programs: data.programs.content,
            entrySource: 'explore_vibe_mate',
          )
        else if (_error != null)
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 56.h),
            child: TextButton(
              onPressed: _reload,
              child: const Text('추천을 불러오지 못했어요. 다시 시도'),
            ),
          )
        else
          const HotProgramsSkeleton(),
      ],
    );
  }
}
