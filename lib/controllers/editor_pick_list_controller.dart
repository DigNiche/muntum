import 'package:flutter/foundation.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/stores/auth_state.dart';

/// Shares server pagination, refresh retention, and stale-response protection.
class EditorPickListController extends ChangeNotifier {
  EditorPickListController({
    required this.service,
    this.manager = false,
    this.pageSize = 20,
  });
  final EditorPickService service;
  final bool manager;
  final int pageSize;
  List<EditorPickData> items = const [];
  bool loading = false;
  bool hasLoaded = false;
  bool hasMore = false;
  int total = 0;
  String? error;
  String search = '';
  int _page = 0;
  int _version = 0;
  bool _disposed = false;

  String? get _owner =>
      AuthState.instance.userId ?? AuthState.instance.accessToken;
  bool get _allowed =>
      !manager || (AuthState.instance.isLoggedIn && AuthState.instance.isAdmin);

  void reset() {
    _version++;
    items = const [];
    hasLoaded = false;
    hasMore = false;
    loading = false;
    total = 0;
    error = null;
    _page = 0;
    notifyListeners();
  }

  void remove(String id) {
    _version++;
    items = items.where((item) => item.id != id).toList();
    total = total > 0 ? total - 1 : 0;
    loading = false;
    // Deletion shifts offset pages. Restart at page zero before appending again.
    _page = 0;
    hasMore = true;
    notifyListeners();
  }

  Future<void> searchFor(String value) async {
    search = value.trim();
    reset();
    await load();
  }

  Future<void> load({bool refresh = false, bool more = false}) async {
    if (!_allowed || _disposed || (more && (loading || !hasMore))) return;
    final version = ++_version;
    final owner = _owner;
    final page = more ? _page : 0;
    loading = true;
    error = null;
    notifyListeners();
    bool canPublish() =>
        !_disposed &&
        version == _version &&
        _allowed &&
        (!manager || owner == _owner);
    try {
      final result = await service.fetchList(
        manager: manager,
        search: search,
        page: page,
        size: pageSize,
      );
      if (!canPublish()) return;
      final merged = <String, EditorPickData>{
        if (more)
          for (final item in items) item.id: item,
        for (final item in result.content) item.id: item,
      };
      items = merged.values.toList();
      total = result.totalElements;
      hasMore = result.hasMore;
      _page = result.page + 1;
      hasLoaded = true;
    } catch (exception) {
      if (!canPublish()) return;
      error = exception is ApiException
          ? exception.message
          : '에디터픽을 불러오지 못했어요.';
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
