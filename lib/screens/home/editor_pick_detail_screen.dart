import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/app_refresh_indicator.dart';
import 'package:muntum/components/cards/map_horizontal_card.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/components/retrying_network_image.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/home/components/feed/feed_program_tile.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/services/scrap_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/stores/editor_pick_store.dart';
import 'package:muntum/stores/program_scrap_store.dart';

/// Fetches a public detail and reuses program detail/scrap actions.
class EditorPickDetailScreen extends StatefulWidget {
  const EditorPickDetailScreen({
    super.key,
    required this.pick,
    this.service,
    this.scrapService,
  });
  final EditorPickData pick;
  final EditorPickService? service;
  final ScrapService? scrapService;
  @override
  State<EditorPickDetailScreen> createState() => _EditorPickDetailScreenState();
}

class _EditorPickDetailScreenState extends State<EditorPickDetailScreen> {
  late EditorPickData _pick;
  late final EditorPickService _service;
  bool _loading = false;
  bool _scrapsReady = false;
  String? _error;
  String? _scrapError;
  bool _missing = false;
  int _version = 0;
  int _scrapVersion = 0;
  bool get _loggedIn => AuthState.instance.isLoggedIn;
  @override
  void initState() {
    super.initState();
    _pick = widget.pick;
    _service = widget.service ?? EditorPickService();
    AuthState.instance.addListener(_authChanged);
    EditorPickStore.instance.addListener(_changed);
    if (!_pick.hasDetails) {
      _load();
    } else {
      _syncScraps();
    }
  }

  void _authChanged() {
    _scrapVersion++;
    setState(() {
      _scrapsReady = false;
      _scrapError = null;
    });
    _syncScraps();
  }

  void _changed() {
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    final version = ++_version;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final pick = await _service.fetchDetail(widget.pick.id);
      if (!mounted || version != _version) return;
      setState(() {
        _pick = pick;
        _missing = false;
      });
      await _syncScraps();
    } catch (exception) {
      if (!mounted || version != _version) return;
      setState(
        () => _error = exception is ApiException
            ? exception.message
            : '에디터픽을 불러오지 못했어요.',
      );
      if (exception is ApiException && exception.statusCode == 404) {
        _missing = true;
      }
      if (refresh) rethrow;
    } finally {
      if (mounted && version == _version) setState(() => _loading = false);
    }
  }

  Future<void> _syncScraps() async {
    if (!_loggedIn || !_pick.hasDetails) return;
    final programs = _pick.programs
        .map((item) => item.source)
        .nonNulls
        .toList();
    if (programs.isEmpty) return;
    final version = ++_scrapVersion;
    final owner = AuthState.instance.userId ?? AuthState.instance.accessToken;
    try {
      final ids = await (widget.scrapService ?? ScrapService())
          .fetchScrappedIdsFor(programs.map((item) => item.id).toSet());
      if (!mounted ||
          version != _scrapVersion ||
          !_loggedIn ||
          owner !=
              (AuthState.instance.userId ?? AuthState.instance.accessToken)) {
        return;
      }
      for (final program in programs) {
        ProgramScrapStore.instance.setScrapped(
          program,
          ids.contains(program.id),
          notify: false,
        );
      }
      setState(() {
        _scrapsReady = true;
        _scrapError = null;
      });
    } catch (_) {
      if (mounted && version == _scrapVersion) {
        setState(() => _scrapError = '스크랩 상태를 불러오지 못했어요. 다시 시도');
      }
    }
  }

  @override
  void dispose() {
    AuthState.instance.removeListener(_authChanged);
    EditorPickStore.instance.removeListener(_changed);
    _version++;
    _scrapVersion++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: AppRefreshIndicator(
          onRefresh: () async {
            await _load(refresh: true);
          },
          child: SingleChildScrollView(
            key: PageStorageKey('editor-pick-detail-${widget.pick.id}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    AspectRatio(
                      aspectRatio: 390 / 242,
                      child: !_missing && _pick.imageUrl?.isNotEmpty == true
                          ? RetryingNetworkImage(url: _pick.imageUrl)
                          : const ColoredBox(color: AppColors.gray100),
                    ),
                    AppBarWidget(
                      centerType: AppBarCenterType.none,
                      leadingIcon: 'arrow_left.svg',
                      onLeadingTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 690),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20.w, 40.h, 20.w, 40.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_error != null && (_missing || !_pick.hasDetails))
                            TextButton(
                              onPressed: _load,
                              child: Text('$_error\n다시 시도'),
                            )
                          else ...[
                            Text(
                              _pick.title,
                              style: AppTypography.title2.copyWith(
                                color: AppColors.gray900,
                              ),
                            ),
                            if (_loading && !_pick.hasDetails) ...[
                              SizedBox(height: 16.h),
                              SkeletonBlock(height: 120.h, radius: 8.r),
                            ] else ...[
                              if (_pick.description.isNotEmpty) ...[
                                SizedBox(height: 16.h),
                                Text(
                                  _pick.description,
                                  style: AppTypography.body2.copyWith(
                                    color: AppColors.gray600,
                                  ),
                                ),
                              ],
                              if (_error != null)
                                TextButton(
                                  onPressed: _load,
                                  child: Text('$_error\n다시 시도'),
                                ),
                              if (_scrapError != null)
                                TextButton(
                                  onPressed: _syncScraps,
                                  child: Text(_scrapError!),
                                ),
                              if (_pick.programs.isEmpty &&
                                  _pick.hasDetails) ...[
                                SizedBox(height: 40.h),
                                Text(
                                  '공개 가능한 프로그램이 없어요.',
                                  style: AppTypography.body2.copyWith(
                                    color: AppColors.gray600,
                                  ),
                                ),
                              ],
                              if (_pick.programs.isNotEmpty)
                                SizedBox(height: 40.h),
                              for (
                                var index = 0;
                                index < _pick.programs.length;
                                index++
                              ) ...[
                                if (index > 0) SizedBox(height: 20.h),
                                if (_pick.programs[index].source
                                    case final program?)
                                  MapHorizontalCard(
                                    program: program,
                                    entrySource: 'editor_pick',
                                    enableScrap: !_loggedIn || _scrapsReady,
                                    scrappedOverride:
                                        !_loggedIn || !_scrapsReady
                                        ? false
                                        : null,
                                  )
                                else
                                  FeedProgramTile(
                                    program: _pick.programs[index],
                                  ),
                              ],
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
