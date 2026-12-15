import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:muntum/components/layout_skeletons.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/api/api_response.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_program_tile.dart';

Future<ProgramModel?> showEditorPickProgramSearch(
  BuildContext context, {
  required ProgramService service,
  required Set<String> selectedIds,
  Future<PageResponse<ProgramModel>> Function({
    String? search,
    int page,
    int size,
  })?
  loadOptions,
}) => showModalBottomSheet<ProgramModel>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: AppColors.white,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
  ),
  builder: (_) => EditorPickProgramSearchSheet(
    service: service,
    selectedIds: selectedIds,
    loadOptions: loadOptions,
  ),
);

class EditorPickProgramSearchSheet extends StatefulWidget {
  const EditorPickProgramSearchSheet({
    super.key,
    required this.service,
    this.selectedIds = const {},
    this.loadOptions,
  });
  final ProgramService service;
  final Set<String> selectedIds;
  final Future<PageResponse<ProgramModel>> Function({
    String? search,
    int page,
    int size,
  })?
  loadOptions;

  @override
  State<EditorPickProgramSearchSheet> createState() =>
      _EditorPickProgramSearchSheetState();
}

class _EditorPickProgramSearchSheetState
    extends State<EditorPickProgramSearchSheet> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _programs = <ProgramModel>[];
  Timer? _debounce;
  String _query = '';
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 0;
  int _requestId = 0;
  bool _selecting = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onQueryChanged);
    _scrollController.addListener(_onScroll);
    _load(reset: true);
  }

  void _onQueryChanged() {
    final query = _controller.text.trim();
    if (query == _query) return;
    _query = query;
    // Invalidate in-flight results immediately, including during the debounce.
    _requestId++;
    _debounce?.cancel();
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
      _programs.clear();
    });
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => _load(reset: true),
    );
  }

  void _onScroll() {
    if (_scrollController.hasClients &&
        _scrollController.position.extentAfter < 200.h) {
      _load();
    }
  }

  Future<void> _load({bool reset = false}) async {
    if (!reset && (_loading || _loadingMore || !_hasMore || _error != null)) {
      return;
    }
    _debounce?.cancel();
    final requestId = ++_requestId;
    final page = reset ? 0 : _page;
    setState(() {
      _error = null;
      if (reset) {
        _programs.clear();
        _loading = true;
      } else {
        _loadingMore = true;
      }
    });
    if (reset && _scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    try {
      // Same endpoint, sort and pagination contract as the app's program search.
      final response = widget.loadOptions != null
          ? await widget.loadOptions!(
              search: _query.isEmpty ? null : _query,
              page: page,
              size: 20,
            )
          : await widget.service.fetchPrograms(
              search: _query.isEmpty ? null : _query,
              page: page,
              size: 20,
              authorized: true,
            );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        final merged = <String, ProgramModel>{
          for (final item in _programs) item.id: item,
          for (final item in response.content)
            if (!widget.selectedIds.contains(item.id) &&
                item.status != 'HIDDEN' &&
                item.status != 'DELETED')
              item.id: item,
        };
        _programs
          ..clear()
          ..addAll(merged.values);
        _page = response.page + 1;
        _hasMore = response.hasMore;
      });
    } catch (error) {
      if (mounted && requestId == _requestId) {
        setState(
          () => _error = error is ApiException
              ? error.message
              : '프로그램을 불러오지 못했어요.',
        );
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _retry() => Center(
    child: TextButton(
      onPressed: () {
        setState(() => _error = null);
        _load(reset: _programs.isEmpty);
      },
      child: Text('$_error\n다시 시도'),
    ),
  );

  void _select(ProgramModel program) {
    if (_selecting) return;
    _selecting = true;
    Navigator.pop(context, program);
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final availableHeight =
        MediaQuery.sizeOf(context).height -
        keyboard -
        MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: availableHeight * .84,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 12.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: AppColors.gray400,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                SizedBox(height: 20.h),
                Text('프로그램 검색', style: AppTypography.headline1),
                SizedBox(height: 16.h),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  style: AppTypography.body3,
                  onSubmitted: (_) => _load(reset: true),
                  decoration: InputDecoration(
                    hintText: '프로그램명을 입력해 주세요.',
                    hintStyle: AppTypography.body3.copyWith(
                      color: AppColors.gray400,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: AppColors.gray900,
                    ),
                    suffixIcon: _controller.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '검색어 지우기',
                            icon: const Icon(
                              Icons.cancel,
                              color: AppColors.gray400,
                            ),
                            onPressed: () {
                              _controller.clear();
                              _load(reset: true);
                            },
                          ),
                    contentPadding: EdgeInsets.symmetric(vertical: 12.h),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10.r),
                      borderSide: const BorderSide(color: AppColors.lineStrong),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10.r),
                      borderSide: const BorderSide(color: AppColors.gray900),
                    ),
                  ),
                ),
                SizedBox(height: 20.h),
                Expanded(
                  child: _loading
                      ? SingleChildScrollView(
                          child: Column(
                            spacing: 12.h,
                            children: [
                              ListItemLayoutSkeleton(
                                type: SkeletonListType.editorProgramPicker,
                              ),
                              ListItemLayoutSkeleton(
                                type: SkeletonListType.editorProgramPicker,
                              ),
                              ListItemLayoutSkeleton(
                                type: SkeletonListType.editorProgramPicker,
                              ),
                            ],
                          ),
                        )
                      : _error != null && _programs.isEmpty
                      ? _retry()
                      : _programs.isEmpty
                      ? Center(
                          child: _hasMore
                              ? TextButton(
                                  onPressed: _load,
                                  child: const Text('더 불러오기'),
                                )
                              : Text(
                                  '선택 가능한 프로그램이 없어요.',
                                  style: AppTypography.body3,
                                ),
                        )
                      : ListView.separated(
                          controller: _scrollController,
                          itemCount:
                              _programs.length +
                              (_hasMore || _error != null ? 1 : 0),
                          separatorBuilder: (_, _) => SizedBox(height: 12.h),
                          itemBuilder: (context, index) {
                            if (index == _programs.length) {
                              if (_error != null) return _retry();
                              if (_loadingMore) {
                                return const ListItemLayoutSkeleton(
                                  type: SkeletonListType.editorProgramPicker,
                                );
                              }
                              return TextButton(
                                onPressed: _load,
                                child: const Text('더 불러오기'),
                              );
                            }
                            final program = _programs[index];
                            return EditorPickProgramTile(
                              program: program,
                              onTap: () => _select(program),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
