import 'dart:math' as math;
import 'package:muntum/components/profile_avatar.dart';

import 'package:muntum/components/author_profile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/curation_like_bar.dart';
import 'package:muntum/components/popup_widget.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/curation_model.dart';
import 'package:muntum/screens/mypage/curator/curation_action_sheet.dart';
import 'package:muntum/screens/mypage/curator/curation_write_screen.dart';
import 'package:muntum/services/curation_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/utils/app_toast.dart';

class ProgramCurationsSection extends StatefulWidget {
  const ProgramCurationsSection({
    super.key,
    required this.programId,
    required this.programTitle,
    this.programPoster,
    this.service,
  });

  final String programId;
  final String programTitle;

  /// The program's main poster, used only as an imageless note's card cover.
  final ImageProvider? programPoster;
  final CurationService? service;

  @override
  State<ProgramCurationsSection> createState() =>
      _ProgramCurationsSectionState();
}

class _ProgramCurationsSectionState extends State<ProgramCurationsSection> {
  late final CurationService _service = widget.service ?? CurationService();
  late Future<List<PublicCurationModel>> _curations;
  final Map<String, Future<PublicCurationModel>> _details = {};
  final Set<String> _removedIds = {};
  final ScrollController _cardsController = ScrollController();

  @override
  void dispose() {
    _cardsController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _curations = _load();
  }

  @override
  void didUpdateWidget(covariant ProgramCurationsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.programId != widget.programId) {
      _details.clear();
      _removedIds.clear();
      _curations = _load();
      if (_cardsController.hasClients) _cardsController.jumpTo(0);
    }
  }

  void _scrollToCard(int index, double cardWidth) {
    if (!_cardsController.hasClients) return;
    final target = ((cardWidth + 12.w) * index).clamp(
      0.0,
      _cardsController.position.maxScrollExtent,
    );
    _cardsController.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Future<PublicCurationModel> _detailFor(PublicCurationModel summary) =>
      _details.putIfAbsent(
        summary.id,
        () => _service.fetchProgramCurationDetail(widget.programId, summary.id),
      );

  Future<List<PublicCurationModel>> _load() async {
    if (widget.programId.isEmpty) return const [];
    try {
      final items = <PublicCurationModel>[];
      var pageNumber = 0;
      while (true) {
        final page = await _service.fetchProgramCurations(
          widget.programId,
          page: pageNumber,
        );
        items.addAll(page.content);
        if (!page.hasMore || page.content.isEmpty) break;
        pageNumber = page.page + 1;
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PublicCurationModel>>(
      future: _curations,
      builder: (context, snapshot) {
        final items = (snapshot.data ?? const <PublicCurationModel>[])
            .where((item) => !_removedIds.contains(item.id))
            .toList();
        if (items.isEmpty) return const SizedBox.shrink();
        final cardWidth = 300.w.clamp(
          0.0,
          MediaQuery.sizeOf(context).width - 40.w,
        );
        final cardHeight = cardWidth * 395 / 300;
        final showLikes = !AuthState.instance.isAdmin;
        final carouselHeight = cardHeight + (showLikes ? 20.h + 16.r : 0);
        Widget cardFor(PublicCurationModel item, {required int index}) =>
            SizedBox(
              width: cardWidth,
              child: Align(
                alignment: Alignment.topCenter,
                child: FutureBuilder<PublicCurationModel>(
                  future: _detailFor(item),
                  builder: (context, detailSnapshot) => _CurationNoteCard(
                    curation: detailSnapshot.data == null
                        ? item
                        : item.mergeDetails(detailSnapshot.data!),
                    // A loaded detail's empty images list is authoritative;
                    // do not revive an old thumbnail from the list response.
                    thumbnailUrl: detailSnapshot.hasData
                        ? detailSnapshot.data!.images.firstOrNull?.imageUrl
                        : item.thumbnailUrl ??
                              item.images.firstOrNull?.imageUrl,
                    programPoster: widget.programPoster,
                    cardHeight: cardHeight,
                    showLikes: showLikes,
                    showNextArrow: index < items.length - 1,
                    showPreviousArrow: index > 0,
                    onNextArrowTap: () => _scrollToCard(index + 1, cardWidth),
                    onPreviousArrowTap: () =>
                        _scrollToCard(index - 1, cardWidth),
                    onTap: () async {
                      final result = await Navigator.push<String>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PublicCurationDetailScreen(
                            programId: widget.programId,
                            programTitle: widget.programTitle,
                            summary: item,
                            showLikeBar: true,
                            service: _service,
                          ),
                        ),
                      );
                      if (!mounted) return;
                      if (result == null) {
                        if (showLikes) {
                          setState(() {
                            _details.remove(item.id);
                          });
                        }
                        return;
                      }
                      setState(() {
                        if (result == 'deleted') _removedIds.add(item.id);
                        _details.clear();
                        _curations = _load();
                      });
                    },
                  ),
                ),
              ),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: AppColors.backgroundNormal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 32.h, 20.w, 18.h),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '큐레이터',
                          style: AppTypography.title3.copyWith(
                            color: AppColors.gray900,
                          ),
                        ),
                        SizedBox(width: 5.w),
                        Padding(
                          padding: EdgeInsets.only(bottom: 2.h),
                          child: SvgPicture.asset(
                            'assets/curator_note_font.svg',
                            key: const ValueKey('curator-note-title-svg'),
                            width: 39.w,
                            height: 21.h,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: carouselHeight,
                    child: items.length == 1
                        ? Center(child: cardFor(items.single, index: 0))
                        : ListView.separated(
                            controller: _cardsController,
                            padding: EdgeInsets.only(
                              left: 20.w,
                              right: math.max(
                                20.w,
                                MediaQuery.sizeOf(context).width -
                                    cardWidth -
                                    20.w,
                              ),
                            ),
                            scrollDirection: Axis.horizontal,
                            itemCount: items.length,
                            separatorBuilder: (_, _) => SizedBox(width: 12.w),
                            itemBuilder: (context, index) =>
                                cardFor(items[index], index: index),
                          ),
                  ),
                  SizedBox(height: 32.h),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CurationNoteCard extends StatelessWidget {
  const _CurationNoteCard({
    required this.curation,
    required this.thumbnailUrl,
    required this.programPoster,
    required this.cardHeight,
    required this.showLikes,
    required this.showNextArrow,
    required this.showPreviousArrow,
    required this.onNextArrowTap,
    required this.onPreviousArrowTap,
    required this.onTap,
  });

  final PublicCurationModel curation;
  final String? thumbnailUrl;
  final ImageProvider? programPoster;
  final double cardHeight;
  final bool showLikes;
  final bool showNextArrow;
  final bool showPreviousArrow;
  final VoidCallback onNextArrowTap;
  final VoidCallback onPreviousArrowTap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final imageHeight = cardHeight * 0.55;
    return Material(
      key: ValueKey('curation-note-${curation.id}'),
      color: AppColors.gray900,
      borderRadius: BorderRadius.circular(10.r),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Column(
              mainAxisSize: showLikes ? MainAxisSize.min : MainAxisSize.max,
              children: [
                SizedBox(
                  height: imageHeight,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _CurationImage(
                        url: thumbnailUrl,
                        fallback: programPoster,
                      ),
                      if (showPreviousArrow)
                        Positioned(
                          left: 8.w,
                          bottom: 7.h,
                          child: IconButton(
                            key: const ValueKey('curator-note-previous-arrow'),
                            onPressed: onPreviousArrowTap,
                            icon: Transform.rotate(
                              angle: math.pi,
                              child: SvgPicture.asset(
                                'assets/icons/curator_note_next_arrow.svg',
                              ),
                            ),
                          ),
                        ),
                      if (showNextArrow)
                        Positioned(
                          right: 8.w,
                          bottom: 7.h,
                          child: IconButton(
                            key: const ValueKey('curator-note-next-arrow'),
                            onPressed: onNextArrowTap,
                            icon: SvgPicture.asset(
                              'assets/icons/curator_note_next_arrow.svg',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Flexible(
                  fit: showLikes ? FlexFit.loose : FlexFit.tight,
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(
                      showLikes ? 20.w : 18.w,
                      28.h,
                      showLikes ? 20.w : 18.w,
                      showLikes ? 24.h : 14.h,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gray900,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(10.r),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: showLikes
                          ? MainAxisSize.min
                          : MainAxisSize.max,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SvgPicture.asset(
                              'assets/curator_by_font.svg',
                              key: const ValueKey('curator-by-font-svg'),
                            ),
                            SizedBox(width: 6.w),
                            Text(
                              curation.curatorName,
                              style: AppTypography.caption1.copyWith(
                                color: AppColors.white,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 12.h),
                        Text(
                          curation.tagline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.title4.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                        SizedBox(height: 10.h),
                        if (curation.content.isNotEmpty)
                          Text(
                            curation.content,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption1.copyWith(
                              color: AppColors.white.withValues(alpha: 0.6),
                            ),
                          ),
                        if (showLikes) ...[
                          SizedBox(height: 10.h),
                          SizedBox(
                            key: ValueKey('curation-card-likes-${curation.id}'),
                            height: 16.r,
                            child: Row(
                              children: [
                                SvgPicture.asset(
                                  curation.like.liked
                                      ? 'assets/icons/heart_filled.svg'
                                      : 'assets/icons/heart_unfilled.svg',
                                  width: 16.r,
                                  height: 16.r,
                                ),
                                SizedBox(width: 6.w),
                                Text(
                                  '${curation.like.count}',
                                  style: AppTypography.caption1.copyWith(
                                    color: AppColors.gray500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              left: 18.w,
              top: imageHeight - 20.r,
              child: ProfileAvatar(
                userId: curation.curatorId,
                role: curation.curatorRole,
                size: ProfileAvatarSize.medium,
                imageUrl: curation.curatorImageUrl,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PublicCurationDetailScreen extends StatefulWidget {
  const PublicCurationDetailScreen({
    super.key,
    required this.programId,
    required this.programTitle,
    required this.summary,
    this.service,
    this.showLikeBar = false,
    this.onProgramTap,
  });

  final String programId;
  final String programTitle;
  final PublicCurationModel summary;
  final CurationService? service;
  final VoidCallback? onProgramTap;

  /// Enabled by public program/feed entries, not by the author's list.
  final bool showLikeBar;

  @override
  State<PublicCurationDetailScreen> createState() =>
      _PublicCurationDetailScreenState();
}

class _PublicCurationDetailScreenState
    extends State<PublicCurationDetailScreen> {
  late final CurationService _service = widget.service ?? CurationService();
  late Future<PublicCurationModel> _detail = _loadDetail();

  Future<PublicCurationModel> _loadDetail() =>
      _service.fetchProgramCurationDetail(widget.programId, widget.summary.id);

  Future<void> _showAuthorActions() async {
    final action = await showCurationActionSheet(context);
    if (!mounted || action == null) return;
    try {
      final mine = await _service.fetchMyDetail(widget.summary.id);
      if (!mounted) return;
      if (action == CurationAction.edit) {
        final updated = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => CurationWriteScreen(
              service: _service,
              initialCuration: mine,
              resubmitAfterUpdate:
                  mine.status == CurationStatus.changesRequested,
            ),
          ),
        );
        if (mounted && updated == true) Navigator.pop(context, 'updated');
        return;
      }
      final confirmed = await showConfirmationPopupWidget(
        context: context,
        title: '작성한 글을 삭제할까요?',
        description: '삭제한 글은 복구할 수 없어요.',
        confirmText: '삭제',
        confirmColor: AppColors.error,
      );
      if (!confirmed || !mounted) return;
      await _service.delete(mine.id);
      if (mounted) Navigator.pop(context, 'deleted');
    } catch (_) {
      if (mounted) showAppToast(context, '글을 처리하지 못했어요.', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      bottomNavigationBar: widget.showLikeBar && !AuthState.instance.isAdmin
          ? FutureBuilder<PublicCurationModel>(
              future: _detail,
              builder: (context, snapshot) => CurationLikeBar(
                curationId: widget.summary.id,
                initialLike: snapshot.data?.like ?? widget.summary.like,
                service: _service,
                available: snapshot.hasData && !snapshot.hasError,
                reload: () async => (await _service.fetchProgramCurationDetail(
                  widget.programId,
                  widget.summary.id,
                )).like,
              ),
            )
          : null,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            SizedBox(height: 50.h),
            ColoredBox(
              color: AppColors.white,
              child: AppBarWidget(
                centerType: AppBarCenterType.text,
                center: widget.programTitle,
                leadingIcon: 'arrow_left.svg',
                onLeadingTap: () => Navigator.pop(context),
                onTrailingTap: widget.onProgramTap,
                trailingTooltip: '프로그램 상세로 이동',
                trailing: widget.onProgramTap == null
                    ? null
                    : SizedBox(
                        width: 24.w,
                        height: 24.w,
                        child: SvgPicture.asset(
                          'assets/icons/arrow_outward.svg',
                          key: const ValueKey('curation-open-program'),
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
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() => FutureBuilder<PublicCurationModel>(
    future: _detail,
    builder: (context, snapshot) {
      final error = snapshot.error;
      if (error is ApiException &&
          error.statusCode == 404 &&
          error.code == 'CU001') {
        return const Center(child: Text('삭제되었거나 조회할 수 없는 큐레이션입니다.'));
      }
      if (snapshot.hasError) {
        return Center(
          child: Padding(
            padding: EdgeInsets.all(20.r),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  error is ApiException ? error.message : '큐레이션 내용을 불러오지 못했어요.',
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: () {
                    final detail = _loadDetail();
                    setState(() {
                      _detail = detail;
                    });
                  },
                  child: const Text('다시 시도'),
                ),
              ],
            ),
          ),
        );
      }
      final detail = snapshot.data == null
          ? widget.summary
          : widget.summary.mergeDetails(snapshot.data!);
      // Card covers (including the program poster) are never note photos.
      final imageUrls = detail.images.map((image) => image.imageUrl).toList();
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 32.h, 20.w, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    detail.tagline,
                    key: const ValueKey('curation-detail-title'),
                    style: AppTypography.title2.copyWith(
                      color: AppColors.gray900,
                    ),
                  ),
                  SizedBox(height: 24.h),
                  AuthorProfile.standard(
                    userId: detail.curatorId,
                    role: detail.curatorRole,
                    imageUrl: detail.curatorImageUrl,
                    name: detail.curatorName,
                    createdAt: detail.formattedCreatedAt,
                    trailing:
                        detail.curatorId != null &&
                            detail.curatorId == AuthState.instance.userId
                        ? GestureDetector(
                            key: const ValueKey('public-curation-actions'),
                            behavior: HitTestBehavior.opaque,
                            onTap: _showAuthorActions,
                            child: Padding(
                              padding: EdgeInsets.all(8.r),
                              child: Icon(
                                Icons.more_vert,
                                size: 20.r,
                                color: AppColors.gray400,
                              ),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
            if (imageUrls.isNotEmpty) ...[
              SizedBox(height: 28.h),
              SizedBox(
                height: 320.w,
                child: ListView.separated(
                  key: const ValueKey('curation-detail-images'),
                  padding: EdgeInsets.symmetric(horizontal: 20.w),
                  scrollDirection: Axis.horizontal,
                  itemCount: imageUrls.length,
                  separatorBuilder: (_, _) => SizedBox(width: 12.w),
                  itemBuilder: (_, index) => ClipRRect(
                    key: ValueKey('curation-detail-image-$index'),
                    borderRadius: BorderRadius.circular(8.r),
                    child: SizedBox(
                      width: 240.w,
                      child: _CurationImage(url: imageUrls[index]),
                    ),
                  ),
                ),
              ),
            ],
            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 50.h),
              child: Text(
                detail.content,
                key: const ValueKey('curation-detail-content'),
                style: AppTypography.body1.copyWith(color: AppColors.gray900),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _CurationImage extends StatelessWidget {
  const _CurationImage({required this.url, this.fallback});
  final String? url;
  final ImageProvider? fallback;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      if (fallback != null) {
        return Image(
          image: fallback!,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.gray100),
        );
      }
      return Container(
        color: AppColors.gray100,
        child: Center(
          child: Icon(Icons.image_outlined, color: AppColors.gray400),
        ),
      );
    }
    return Image.network(
      url!,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        color: AppColors.gray100,
        child: Center(
          child: Icon(Icons.broken_image_outlined, color: AppColors.gray400),
        ),
      ),
    );
  }
}
