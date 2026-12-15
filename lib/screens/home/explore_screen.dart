import 'dart:async';
import 'package:muntum/components/app_refresh_indicator.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:muntum/components/page_header.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/utils/program_card_layout.dart';
import 'package:muntum/screens/home/components/explore_taste_section.dart';
import 'package:muntum/screens/home/components/guest_taste_teaser.dart';
import 'package:muntum/screens/home/components/program_type_tabs.dart';
import 'package:muntum/screens/home/components/section_header.dart';
import 'package:muntum/screens/home/components/two_row_horizontal_card_carousel.dart';
import 'package:muntum/screens/home/components/vertical_card_carousel.dart';
import 'package:muntum/screens/home/components/vibe_mate_section.dart';
import 'package:muntum/screens/home/search_screen.dart';
import 'package:muntum/screens/home/see_more_screen.dart';
import 'package:muntum/services/analytics_service.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/services/guest_taste_service.dart';
import 'package:muntum/services/taste_service.dart';
import 'package:muntum/stores/auth_state.dart';

class ExploreScreen extends StatefulWidget {
  final bool isActive;

  /// The public collection data source, optionally replaced in widget tests.
  final ProgramService? programService;

  /// The guest teaser data source; signed-in users never load it.
  final GuestTasteService? guestTasteService;
  final TasteService? tasteService;

  const ExploreScreen({
    super.key,
    required this.isActive,
    this.programService,
    this.guestTasteService,
    this.tasteService,
  });

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  static const double _collectionProgramsHeight = 370;

  Future<_ExplorePrograms>? _programsFuture;
  Future<List<GuestTasteRecommendation>>? _guestRecommendations;
  late final ProgramService _programService;
  late final GuestTasteService _guestTasteService;
  late bool _loggedIn;
  Filter? _selectedCollectionFilter;
  List<ProgramModel> _filteredCollectionPrograms = const [];
  bool _isLoadingCollection = false;
  int _collectionRequestId = 0;
  final _tasteKey = GlobalKey<ExploreTasteSectionState>();
  final _vibeMateKey = GlobalKey<VibeMateSectionState>();

  Future<void> _refreshPrograms() async {
    final requestId = ++_collectionRequestId;
    final loggedIn = _loggedIn;
    final owner = AuthState.instance.userId ?? AuthState.instance.accessToken;
    final filter = _selectedCollectionFilter;
    final programs = _loadPrograms();
    final filtered = filter == null
        ? null
        : _programService.fetchHotKeywordPrograms(
            programType: ProgramType.fromFilter(filter),
            includeEnded: false,
            size: 8,
          );
    final guests = loggedIn ? null : _guestTasteService.load();
    final tasteRefresh = loggedIn
        ? _tasteKey.currentState?.prepareRefresh()
        : null;
    final vibeRefresh = loggedIn
        ? _vibeMateKey.currentState?.prepareRefresh()
        : null;
    await Future.wait<Object?>([
      programs,
      ?filtered,
      ?guests,
      ?tasteRefresh,
      ?vibeRefresh,
    ]);
    if (!mounted ||
        requestId != _collectionRequestId ||
        loggedIn != _loggedIn ||
        owner !=
            (AuthState.instance.userId ?? AuthState.instance.accessToken)) {
      return;
    }
    final result = await programs;
    final filteredResult = await filtered;
    final guestResult = await guests;
    final applyTasteRefresh = await tasteRefresh;
    final applyVibeRefresh = await vibeRefresh;
    if (!mounted || requestId != _collectionRequestId) return;
    applyTasteRefresh?.call();
    applyVibeRefresh?.call();
    setState(() {
      _programsFuture = Future.value(result);
      if (filteredResult != null) {
        _filteredCollectionPrograms = filteredResult.content;
      }
      if (guestResult != null) {
        _guestRecommendations = Future.value(guestResult);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _programService = widget.programService ?? ProgramService();
    _guestTasteService = widget.guestTasteService ?? GuestTasteService();
    _loggedIn = AuthState.instance.isLoggedIn;
    AuthState.instance.addListener(_handleAuthChange);
    if (widget.isActive) _activate();
  }

  @override
  void didUpdateWidget(covariant ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) _activate();
  }

  void _activate() {
    _programsFuture ??= _loadPrograms();
    if (!_loggedIn) _guestRecommendations = _guestTasteService.load();
    unawaited(AnalyticsService.instance.logHomeTabView('explore'));
  }

  void _handleAuthChange() {
    final loggedIn = AuthState.instance.isLoggedIn;
    if (_loggedIn == loggedIn) return;
    setState(() {
      _loggedIn = loggedIn;
      _guestRecommendations = !loggedIn && widget.isActive
          ? _guestTasteService.load()
          : null;
    });
  }

  void _refreshGuestRecommendations() {
    if (!mounted || _loggedIn || !widget.isActive) return;
    final recommendations = _guestTasteService.load();
    setState(() {
      _guestRecommendations = recommendations;
    });
  }

  @override
  void dispose() {
    AuthState.instance.removeListener(_handleAuthChange);
    super.dispose();
  }

  Widget? _buildGuestTeaser() {
    final recommendations = _guestRecommendations;
    if (_loggedIn || recommendations == null) return null;
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 48.h),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: GuestTasteTeaser(
            recommendations: recommendations,
            isActive: widget.isActive,
            onReenter: _refreshGuestRecommendations,
          ),
        ),
      ),
    );
  }

  Future<void> _selectCollectionFilter(Filter? filter) async {
    if (_selectedCollectionFilter == filter) return;

    final requestId = ++_collectionRequestId;
    setState(() {
      _selectedCollectionFilter = filter;
      _filteredCollectionPrograms = const [];
      _isLoadingCollection = filter != null;
    });
    if (filter == null) return;

    try {
      final page = await _programService.fetchHotKeywordPrograms(
        programType: ProgramType.fromFilter(filter),
        includeEnded: false,
        size: 8,
      );
      if (!mounted || requestId != _collectionRequestId) return;
      setState(() => _filteredCollectionPrograms = page.content);
    } catch (_) {
      if (!mounted || requestId != _collectionRequestId) return;
      setState(() => _filteredCollectionPrograms = const []);
    } finally {
      if (mounted && requestId == _collectionRequestId) {
        setState(() => _isLoadingCollection = false);
      }
    }
  }

  Widget _buildCollectionPrograms(
    List<ProgramModel> allPrograms, {
    bool loading = false,
  }) {
    if (_isLoadingCollection ||
        (loading && _selectedCollectionFilter == null)) {
      return SizedBox(
        height: _collectionProgramsHeight.h,
        child: _buildExploreCollectionSkeleton(),
      );
    }

    final programs = _selectedCollectionFilter == null
        ? allPrograms
        : _filteredCollectionPrograms;
    return SizedBox(
      height: ProgramCardLayout.collectionHeight(context, programs),
      child: VerticalCardCarousel(
        programs: programs,
        entrySource: 'all_collection',
      ),
    );
  }

  Future<_ExplorePrograms> _loadPrograms() async {
    final service = _programService;
    final results = await Future.wait([
      service.fetchBannerPrograms(),
      service.fetchHotKeywordPrograms(includeEnded: false, size: 8),
      service.fetchHotPrograms(size: 8),
      service.fetchClosingSoon(size: 8),
    ]);
    return _ExplorePrograms(
      banners: results[0].content,
      all: results[1].content,
      hot: results[2].content,
      closingSoon: results[3].content,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: ColoredBox(
        color: Colors.transparent,
        child: Column(
          children: [
            SizedBox(height: MediaQuery.paddingOf(context).top),
            PageHeader(
              title: Text(
                '탐색',
                style: AppTypography.title2.copyWith(color: AppColors.gray900),
              ),
              icon: GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SearchScreen(),
                    ),
                  );
                },
                child: SizedBox(
                  width: 24.w,
                  height: 24.h,
                  child: SvgPicture.asset(
                    'assets/icons/search.svg',
                    width: 18.sp,
                    height: 18.sp,
                    colorFilter: const ColorFilter.mode(
                      AppColors.gray900,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: FutureBuilder<_ExplorePrograms>(
                future: _programsFuture,
                builder: (context, snapshot) {
                  final data = snapshot.data;
                  return AppRefreshIndicator(
                    onRefresh: _refreshPrograms,
                    child: ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        if (_loggedIn) ...[
                          if (_programsFuture != null)
                            ExploreTasteSection(
                              key: _tasteKey,
                              loadPrograms: widget.tasteService == null
                                  ? null
                                  : () => widget.tasteService!
                                        .fetchTastePrograms(size: 8),
                            ),
                          SizedBox(height: 32.h),
                          Divider(
                            height: 8.h,
                            thickness: 8.h,
                            color: AppColors.lineNormal,
                          ),
                        ],
                        // The page header and section heading already provide
                        // padding. Keep the guest's first heading at the Figma gap.
                        SizedBox(height: (_loggedIn ? 24 : 6).h),
                        _buildProgramSections(
                          context,
                          data,
                          loading:
                              snapshot.connectionState ==
                                  ConnectionState.waiting &&
                              !snapshot.hasData,
                        ),
                      ],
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

  Widget _buildExploreCollectionSkeleton() => const ProgramCarouselSkeleton();

  Widget _buildProgramSections(
    BuildContext context,
    _ExplorePrograms? data, {
    required bool loading,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader1(
          text: '유형별 모아보기',
          buttonName: '전체보기',
          onButtonTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => SeeMoreScreen(
                  type: SeeMoreType.allPrograms,
                  initialFilter: _selectedCollectionFilter,
                ),
              ),
            );
          },
        ),
        ProgramTypeTabs(
          selectedFilter: _selectedCollectionFilter,
          onSelected: _selectCollectionFilter,
        ),
        SizedBox(height: 16.h),
        _buildCollectionPrograms(data?.all ?? const [], loading: loading),
        ?_buildGuestTeaser(),
        const SectionHeader1(text: '🔥인기 있는', buttonName: ''),
        SizedBox(height: 8.h),
        if (loading)
          const HotProgramsSkeleton()
        else
          TwoRowHorizontalCardCarousel(
            programs: data?.hot ?? const [],
            entrySource: 'all_hot',
          ),
        if (loading || data?.banners.isNotEmpty == true) ...[
          const SectionHeader1(text: '✨새롭게 소개된', buttonName: ''),
          SizedBox(height: 8.h),
          if (loading)
            const ProgramCarouselSkeleton()
          else
            VerticalCardCarousel(
              programs: data?.banners ?? const [],
              entrySource: 'explore_newly_introduced',
            ),
        ],
        if (_loggedIn && _programsFuture != null)
          VibeMateSection(
            key: _vibeMateKey,
            service: _programService,
            isActive: widget.isActive,
          ),
        SectionHeader1(
          text: '⏰ 이번달에 끝나는',
          buttonName: '전체보기',
          onButtonTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    const SeeMoreScreen(type: SeeMoreType.endingThisMonth),
              ),
            );
          },
        ),
        SizedBox(height: 8.h),
        if (loading)
          const ProgramCarouselSkeleton()
        else
          VerticalCardCarousel(
            programs: data?.closingSoon ?? const [],
            entrySource: 'all_closing_soon',
          ),
      ],
    );
  }
}

class _ExplorePrograms {
  final List<ProgramModel> banners;
  final List<ProgramModel> all;
  final List<ProgramModel> hot;
  final List<ProgramModel> closingSoon;

  const _ExplorePrograms({
    required this.banners,
    required this.all,
    required this.hot,
    required this.closingSoon,
  });
}
