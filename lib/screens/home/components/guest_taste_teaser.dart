import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/retrying_network_image.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/screens/home/components/guest_taste_motion.dart';
import 'package:muntum/screens/onboarding/initial_screen.dart';
import 'package:muntum/services/guest_taste_service.dart';

/// A decorative guest preview; only its login button is interactive.
class GuestTasteTeaser extends StatefulWidget {
  /// Creates a preview that pauses offscreen without losing its animation phase.
  const GuestTasteTeaser({
    super.key,
    required this.recommendations,
    required this.isActive,
    this.onReenter,
  });

  /// A fresh public recommendation set for this screen entry.
  final Future<List<GuestTasteRecommendation>> recommendations;

  /// Whether Explore is the selected navigation tab.
  final bool isActive;

  /// Refreshes the sample when returning from another route.
  final VoidCallback? onReenter;

  @override
  State<GuestTasteTeaser> createState() => _GuestTasteTeaserState();
}

class _GuestTasteTeaserState extends State<GuestTasteTeaser>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        AutomaticKeepAliveClientMixin {
  final _cardKey = GlobalKey();
  late final AnimationController _controller;
  ScrollPosition? _scrollPosition;
  List<GuestTasteRecommendation> _items = const [];
  int _centerIndex = 0;
  int _requestGeneration = 0;
  bool _foreground = true;
  bool _visible = false;
  bool _tickerEnabled = true;
  bool _reduceMotion = false;
  bool _routeCurrent = true;
  bool _hadRoute = false;
  bool _visibilityScheduled = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _controller = AnimationController(
      vsync: this,
      duration: GuestTasteMotion.cycle,
    )..addStatusListener(_advance);
    _load();
  }

  Future<void> _load() async {
    final generation = ++_requestGeneration;
    try {
      final items = await widget.recommendations;
      if (!mounted || generation != _requestGeneration) return;
      setState(() => _items = items);
      _scheduleVisibility();
    } catch (_) {
      // Keep the designed frame and login action; never fabricate social proof.
      if (!mounted || generation != _requestGeneration) return;
      setState(() => _items = const []);
    }
  }

  @override
  void didUpdateWidget(covariant GuestTasteTeaser oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recommendations != widget.recommendations) {
      _controller.stop();
      _controller.value = 0;
      _centerIndex = 0;
      _items = const [];
      _load();
    }
    _syncPlayback();
    _scheduleVisibility();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (_scrollPosition != position) {
      _scrollPosition?.removeListener(_scheduleVisibility);
      _scrollPosition = position;
      position?.addListener(_scheduleVisibility);
    }
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (_hadRoute && !_routeCurrent && current) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.isActive) widget.onReenter?.call();
      });
    }
    _hadRoute = true;
    _routeCurrent = current;
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _centerIndex = 0;
      _controller.value = 0;
    }
    _syncPlayback();
    _scheduleVisibility();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncPlayback();
  }

  void _advance(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    setState(() => _centerIndex = (_centerIndex + 1) % _items.length);
    _controller.value = 0;
    _syncPlayback();
  }

  void _syncPlayback() {
    final canPlay =
        _items.length >= 4 &&
        widget.isActive &&
        _foreground &&
        _visible &&
        _routeCurrent &&
        _tickerEnabled &&
        !_reduceMotion;
    if (canPlay) {
      if (!_controller.isAnimating) _controller.forward();
    } else {
      // stop(), unlike TickerMode alone, excludes hidden elapsed wall time.
      _controller.stop();
    }
  }

  void _scheduleVisibility() {
    if (_visibilityScheduled) return;
    _visibilityScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _visibilityScheduled = false;
      if (!mounted) return;
      final box = _cardKey.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) return;
      var viewport = Offset.zero & MediaQuery.sizeOf(context);
      // Intersect every ancestor viewport, not just the whole device screen.
      _cardKey.currentContext!.visitAncestorElements((element) {
        final object = element.renderObject;
        if (object is RenderAbstractViewport && object is RenderBox) {
          final viewportBox = object as RenderBox;
          if (!viewportBox.hasSize) return true;
          viewport = viewport.intersect(
            viewportBox.localToGlobal(Offset.zero) & viewportBox.size,
          );
        }
        return true;
      });
      final bounds = box.localToGlobal(Offset.zero) & box.size;
      _visible =
          viewport.width > 0 &&
          viewport.height > 0 &&
          bounds.overlaps(viewport);
      final position = _scrollPosition;
      final scrollingViewport = RenderAbstractViewport.maybeOf(box);
      if (position != null &&
          scrollingViewport != null &&
          position.hasContentDimensions) {
        // Kept-alive sliver children retain their last paint transform while
        // offscreen. Their absolute reveal offset still tracks scroll position.
        final leading = scrollingViewport.getOffsetToReveal(box, 0).offset;
        final extent = position.axis == Axis.vertical
            ? box.size.height
            : box.size.width;
        _visible =
            _visible &&
            leading + extent > position.pixels &&
            leading < position.pixels + position.viewportDimension;
      }
      _syncPlayback();
    });
  }

  @override
  void dispose() {
    _requestGeneration++;
    _scrollPosition?.removeListener(_scheduleVisibility);
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    _scheduleVisibility();
    return LayoutBuilder(
      builder: (context, constraints) {
        final unit = constraints.maxWidth / 350;
        return Container(
          key: _cardKey,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16 * unit),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.black, Color(0xFF3B3B3B)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  24 * unit,
                  28 * unit,
                  24 * unit,
                  0,
                ),
                child: Text(
                  '다른 사용자는 취향 키워드로\n이런 프로그램을 추천받았어요',
                  style: AppTypography.title4.copyWith(
                    fontSize: 18 * unit,
                    height: 25 / 18,
                    letterSpacing: -.27 * unit,
                    color: Colors.white,
                  ),
                ),
              ),
              SizedBox(height: 44 * unit),
              ExcludeSemantics(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    key: const ValueKey('guest-taste-animation'),
                    animation: _controller,
                    builder: (context, _) => _buildArc(unit),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  24 * unit,
                  12 * unit,
                  24 * unit,
                  24 * unit,
                ),
                child: TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => const InitialScreen(showBackButton: true),
                    ),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.gray900,
                    minimumSize: Size(0, 48 * unit),
                    padding: EdgeInsets.symmetric(
                      horizontal: 12 * unit,
                      vertical: 12 * unit,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8 * unit),
                    ),
                  ),
                  child: Text(
                    '로그인하고 추천 받기',
                    textAlign: TextAlign.center,
                    style: AppTypography.button1.copyWith(
                      fontSize: 16 * unit,
                      letterSpacing: -.4 * unit,
                      color: AppColors.gray900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildArc(double unit) {
    final ready = _items.length >= 4;
    final transition = GuestTasteMotion.transition(_controller.value);
    final outgoing = GuestTasteMotion.outgoingChip(transition);
    final incoming = GuestTasteMotion.incomingChip(transition);
    return SizedBox(
      height:
          164 * unit +
          (MediaQuery.textScalerOf(context).scale(12 * unit) - 12 * unit).clamp(
            0,
            double.infinity,
          ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var slot = -1; slot <= (ready ? 2 : 1); slot++)
            _buildPoster(slot, ready ? transition : 0, unit, ready),
          if (ready) ...[
            _buildChip(
              _items[_centerIndex].keyword,
              1 - outgoing,
              -14 * outgoing,
              unit,
              'outgoing-keyword',
            ),
            _buildChip(
              _items[(_centerIndex + 1) % _items.length].keyword,
              incoming,
              14 * (1 - incoming),
              unit,
              'incoming-keyword',
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPoster(int slot, double transition, double unit, bool ready) {
    final item = ready ? _items[(_centerIndex + slot) % _items.length] : null;
    final angle = GuestTasteMotion.angle(slot, transition);
    final offset = GuestTasteMotion.offset(angle) * unit;
    return Positioned.fill(
      key: item == null
          ? ValueKey('placeholder-$slot')
          : ValueKey(item.program.id),
      child: Align(
        alignment: Alignment.topCenter,
        child: Transform.translate(
          offset: offset,
          child: Transform.rotate(
            angle: angle,
            child: Opacity(
              opacity: GuestTasteMotion.opacity(angle),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8 * unit),
                child: SizedBox(
                  width: 100 * unit,
                  height: 133 * unit,
                  child: RetryingNetworkImage(
                    url: item?.program.imageUrls.firstWhere(
                      (url) => url.isNotEmpty,
                      orElse: () => '',
                    ),
                    placeholderColor: const Color(0xFFD9D9D9),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChip(
    String keyword,
    double opacity,
    double y,
    double unit,
    String key,
  ) {
    return Positioned(
      top: 119 * unit,
      left: 24 * unit,
      right: 24 * unit,
      child: Transform.translate(
        offset: Offset(0, y * unit),
        child: Opacity(
          key: ValueKey(key),
          opacity: opacity,
          child: Center(
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: 12 * unit,
                vertical: 6 * unit,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF535353),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '# $keyword',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption2.copyWith(
                  fontSize: 12 * unit,
                  letterSpacing: -.18 * unit,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
