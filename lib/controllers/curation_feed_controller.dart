import 'package:flutter/foundation.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/services/curation_service.dart';

/// Pages public notes without replacing visible content during refresh.
class CurationFeedController extends ChangeNotifier {
  CurationFeedController({required this.service, this.pageSize = 20});
  final CurationService service;
  final int pageSize;
  List<CuratorFeedPostData> items = const [];
  bool hasLoaded = false;
  bool loading = false;
  bool hasMore = false;
  String? error;
  bool _failedLoadMore = false;
  int _nextPage = 0;
  int _version = 0;
  bool _disposed = false;

  void reset() {
    _version++;
    items = const [];
    hasLoaded = false;
    loading = false;
    hasMore = false;
    error = null;
    _failedLoadMore = false;
    _nextPage = 0;
    notifyListeners();
  }

  Future<void> retry() async {
    try {
      await load(more: _failedLoadMore, refresh: hasLoaded && !_failedLoadMore);
    } catch (_) {
      // Button retries have no refresh wrapper; load already publishes the error.
    }
  }

  Future<void> load({bool refresh = false, bool more = false}) async {
    if (_disposed || (more && (loading || !hasMore))) return;
    final version = ++_version;
    bool canPublish() => !_disposed && version == _version;
    final pagesToRefresh = refresh && _nextPage > 0 ? _nextPage : 1;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final staged = <String, CuratorFeedPostData>{
        if (more)
          for (final item in items) item.id: item,
      };
      var page = more ? _nextPage : 0;
      var next = false;
      do {
        final response = await service.fetchPublicFeed(
          page: page,
          size: pageSize,
        );
        if (!canPublish()) return;
        for (final item in response.content) {
          staged[item.id] = item;
        }
        next = response.hasMore;
        page++;
        if (more || !refresh || !next) break;
      } while (page < pagesToRefresh);
      items = staged.values.toList();
      _nextPage = page;
      hasMore = next;
      hasLoaded = true;
    } catch (exception) {
      if (!canPublish()) return;
      error = exception is ApiException
          ? exception.message
          : '큐레이션 노트를 불러오지 못했어요.';
      _failedLoadMore = more;
      if (refresh) rethrow;
    } finally {
      if (canPublish()) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _version++;
    super.dispose();
  }
}
