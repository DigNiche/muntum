import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/app_scroll_behavior.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/utils/app_toast.dart';

/// Shares refresh styling and permits dragging even when a list is short.
class AppRefreshIndicator extends StatefulWidget {
  const AppRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
  }) : scrollable = true;

  /// Makes an empty/error message fill a refreshable scroll viewport.
  const AppRefreshIndicator.placeholder({
    super.key,
    required this.onRefresh,
    required this.child,
  }) : scrollable = false;

  final Future<void> Function() onRefresh;
  final Widget child;
  final bool scrollable;

  @override
  State<AppRefreshIndicator> createState() => _AppRefreshIndicatorState();
}

class _AppRefreshIndicatorState extends State<AppRefreshIndicator> {
  Future<void>? _pending;

  Future<void> _refresh() => _pending ??= _performRefresh();

  Future<void> _performRefresh() async {
    try {
      await Future<void>.sync(widget.onRefresh);
    } catch (_) {
      if (mounted) {
        showAppToast(context, '새로고침하지 못했어요. 잠시 후 다시 시도해주세요.', isError: true);
      }
    } finally {
      _pending = null;
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: AppColors.gray900,
    backgroundColor: AppColors.white,
    onRefresh: _refresh,
    child: ScrollConfiguration(
      behavior: const AppScrollBehavior().copyWith(
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
      ),
      child: widget.scrollable
          ? widget.child
          : CustomScrollView(
              slivers: [
                SliverFillRemaining(hasScrollBody: false, child: widget.child),
              ],
            ),
    ),
  );
}
