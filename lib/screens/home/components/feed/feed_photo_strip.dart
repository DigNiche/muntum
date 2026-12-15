import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/retrying_network_image.dart';
import 'package:muntum/constants/colors.dart';

/// Browses every photo horizontally without stealing vertical feed input.
class FeedPhotoStrip extends StatefulWidget {
  const FeedPhotoStrip({
    super.key,
    required this.postId,
    required this.imageUrls,
  });

  final String postId;
  final List<String> imageUrls;

  @override
  State<FeedPhotoStrip> createState() => _FeedPhotoStripState();
}

class _FeedPhotoStripState extends State<FeedPhotoStrip> {
  Drag? _feedDrag;

  ScrollPosition? get _feedPosition =>
      Scrollable.maybeOf(context, axis: Axis.vertical)?.position;

  void _startFeedDrag(DragStartDetails details) {
    _feedDrag = _feedPosition?.drag(details, () => _feedDrag = null);
  }

  void _cancelFeedDrag() => _feedDrag?.cancel();

  void _updateFeedDrag(DragUpdateDetails details) => _feedDrag?.update(details);

  void _endFeedDrag(DragEndDetails details) => _feedDrag?.end(details);

  void _routeVerticalWheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final delta = event.scrollDelta;
    if (delta.dy == 0 || delta.dy.abs() < delta.dx.abs()) return;

    // Preserve the platform's explicit Shift+wheel horizontal shortcut.
    final modifiers = ScrollConfiguration.of(context).pointerAxisModifiers;
    if (event.kind == PointerDeviceKind.mouse &&
        HardwareKeyboard.instance.logicalKeysPressed.any(modifiers.contains)) {
      return;
    }
    final position = _feedPosition;
    if (position == null) return;

    // This listener is INSIDE the horizontal viewport. Resolve the dominant
    // vertical signal before its small dx can be consumed by that viewport.
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      position.pointerScroll(delta.dy);
      event.respond(allowPlatformDefault: false);
    });
  }

  @override
  void dispose() {
    _cancelFeedDrag();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 107.h,
    child: LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        child: Listener(
          onPointerSignal: _routeVerticalWheel,
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              _VerticalFirstDragRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    _VerticalFirstDragRecognizer
                  >(
                    () => _VerticalFirstDragRecognizer(),
                    (recognizer) => recognizer
                      ..supportedDevices = ScrollConfiguration.of(
                        context,
                      ).dragDevices
                      ..gestureSettings = MediaQuery.gestureSettingsOf(context)
                      ..onStart = _startFeedDrag
                      ..onUpdate = _updateFeedDrag
                      ..onEnd = _endFeedDrag
                      ..onCancel = _cancelFeedDrag,
                  ),
            },
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (index, imageUrl) in widget.imageUrls.indexed) ...[
                    if (index > 0) SizedBox(width: 8.w),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8.r),
                      child: SizedBox(
                        key: ValueKey('${widget.postId}-photo-$index'),
                        width: 80.w,
                        height: 107.h,
                        child: RetryingNetworkImage(
                          url: imageUrl,
                          placeholderColor: AppColors.gray100,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Nested axis recognizers can both cross their threshold in one trackpad
/// update. The inner horizontal one normally wins, even when dy is much larger.
/// Being inside it lets this recognizer give vertical intent to the feed first;
/// horizontal intent still uses Flutter's standard horizontal scrolling.
class _VerticalFirstDragRecognizer extends VerticalDragGestureRecognizer {
  Offset _travel = Offset.zero;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _travel = Offset.zero;
    super.addAllowedPointer(event);
  }

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    _travel = Offset.zero;
    super.addAllowedPointerPanZoom(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) _travel += event.delta;
    if (event is PointerPanZoomUpdateEvent) _travel += event.panDelta;
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      _travel.dy.abs() >= _travel.dx.abs() &&
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      );
}
