import 'dart:async';

import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/app_toast_content.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/components/filter_chip.dart';
import 'package:muntum/components/popup_widget.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/keyword_model.dart';
import 'package:muntum/models/keyword_type.dart';
import 'package:muntum/screens/mypage/manager/components/keyword_name_field.dart';
import 'package:muntum/services/keyword_service.dart';
import 'package:muntum/stores/auth_state.dart';

/// The server-confirmed outcome returned to the management list.
enum KeywordEditAction { created, updated, deleted }

/// A confirmed mutation, never an optimistic draft.
class KeywordEditResult {
  /// Creates a result after the corresponding request has succeeded.
  const KeywordEditResult(this.action, this.keyword);

  /// The completed operation.
  final KeywordEditAction action;

  /// The returned keyword, or the detail that was deleted.
  final KeywordModel keyword;
}

/// Opens the name and type editor above the keyboard.
Future<KeywordEditResult?> showKeywordEditSheet(
  BuildContext context, {
  required KeywordService service,
  KeywordModel? keyword,
}) => showModalBottomSheet<KeywordEditResult>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  backgroundColor: AppColors.white,
  barrierColor: AppColors.dimLight,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(10.r)),
  ),
  builder: (_) => KeywordEditSheet(service: service, keyword: keyword),
);

/// Edits a keyword's name and type while preserving its optional metadata.
class KeywordEditSheet extends StatefulWidget {
  /// Creates an add sheet when [keyword] is omitted, or an edit sheet otherwise.
  const KeywordEditSheet({super.key, required this.service, this.keyword});

  /// The injected, authenticated keyword data source.
  final KeywordService service;

  /// The list item used for immediate prefill before retrieving its detail.
  final KeywordModel? keyword;

  @override
  State<KeywordEditSheet> createState() => _KeywordEditSheetState();
}

class _KeywordEditSheetState extends State<KeywordEditSheet> {
  late final TextEditingController _controller;
  final _focusNode = FocusNode();
  final _userId = AuthState.instance.userId;
  KeywordModel? _detail;
  KeywordType? _selectedType;
  bool _typeChanged = false;
  bool _loadingDetail = false;
  bool _busy = false;
  String? _error;
  String? _typeError;
  final _toast = OverlayPortalController();
  Timer? _toastTimer;
  String _toastMessage = '';
  double _toastBottom = 0;

  bool get _editing => widget.keyword != null;
  bool get _authorized =>
      AuthState.instance.isLoggedIn &&
      AuthState.instance.isAdmin &&
      AuthState.instance.userId == _userId;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.keyword?.name ?? '');
    _selectedType = KeywordType.fromApiValue(widget.keyword?.type);
    if (_editing) _loadDetail();
  }

  Future<void> _loadDetail() async {
    if (!_authorized) return;
    setState(() {
      _loadingDetail = true;
      _error = null;
    });
    try {
      final detail = await widget.service.fetchManagementKeyword(
        widget.keyword!.id,
      );
      if (!mounted || !_authorized) return;
      // A late detail response must not replace a name already being typed.
      if (_controller.text == widget.keyword!.name) {
        _controller.text = detail.name;
      }
      setState(() {
        _detail = detail;
        // A late detail response must not override an explicit chip selection.
        if (!_typeChanged) {
          _selectedType = KeywordType.fromApiValue(detail.type);
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _loadingDetail = false);
    }
  }

  String _errorText(Object error) => switch (error) {
    ApiException() => error.message,
    FormatException() => error.message,
    _ => '요청을 처리하지 못했어요. 연결을 확인하고 다시 시도해주세요.',
  };

  Future<void> _save() async {
    if (_busy ||
        _loadingDetail ||
        !_authorized ||
        (_editing && _detail == null)) {
      return;
    }
    final name = _controller.text.trim();
    if (name.isEmpty || name.runes.length > 50) {
      setState(() => _error = '키워드는 1~50자로 입력해주세요.');
      _focusNode.requestFocus();
      return;
    }
    final type = _selectedType;
    if (type == null) {
      setState(() => _typeError = '유형을 선택해주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _typeError = null;
    });
    try {
      final keyword = _editing
          ? await widget.service.renameManagementKeyword(
              _detail!,
              name,
              type: type,
            )
          : await widget.service.createManagementKeyword(name, type: type);
      if (!mounted || !_authorized) return;
      setState(() => _busy = false);
      Navigator.pop(
        context,
        KeywordEditResult(
          _editing ? KeywordEditAction.updated : KeywordEditAction.created,
          keyword,
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (_busy || _loadingDetail || _detail == null || !_authorized) return;
    _focusNode.unfocus();
    final confirmed = await showConfirmationPopupWidget(
      context: context,
      title: "‘${_detail!.name}’\n키워드를 삭제할까요?",
      description: '삭제된 데이터는 복구할 수 없어요.',
      confirmText: '삭제',
      confirmColor: AppColors.error,
    );
    if (!confirmed || !mounted || !_authorized) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.deleteManagementKeyword(_detail!.id);
      if (!mounted || !_authorized) return;
      setState(() => _busy = false);
      Navigator.pop(
        context,
        KeywordEditResult(KeywordEditAction.deleted, _detail!),
      );
    } catch (error) {
      if (!mounted || !_authorized) return;
      if (error is ApiException &&
          error.statusCode == 409 &&
          error.code == 'K004') {
        _showDeletionConflict(error.body);
      } else {
        setState(() => _error = _errorText(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showDeletionConflict(Object? body) {
    final data = body is Map ? body['data'] : null;
    final programs = data is Map ? data['programs'] : null;
    final total = data is Map ? data['programCount'] : null;
    final count = total is int && total > 0
        ? total
        : programs is List
        ? programs.length
        : 0;
    final first = programs is List ? programs.firstOrNull : null;
    final title = first is Map ? first['title'] : null;
    String target = count > 0 ? '연결된 프로그램 $count개' : '연결된 프로그램';
    if (title is String && title.trim().isNotEmpty) {
      final name = title.trim().replaceAll(RegExp(r'\s+'), ' ');
      final short = name.characters.length > 18
          ? '${name.characters.take(18)}…'
          : name;
      target = count > 1 ? '‘$short’ 외 ${count - 1}개 프로그램' : '‘$short’ 프로그램';
    }
    _toastMessage = '$target에\n다른 키워드를 추가한 후 삭제해 주세요.';
    _toastTimer?.cancel();
    final screen = MediaQuery.of(context);
    final aboveSheet = (context.size?.height ?? 0) + 12.h;
    _toastBottom = aboveSheet + 140.h < screen.size.height
        ? aboveSheet
        : screen.viewPadding.bottom + 84.h;
    _toast.show();
    _toastTimer = Timer(const Duration(seconds: 4), _toast.hide);
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Widget _button(String text, VoidCallback? onTap, {bool secondary = false}) =>
      SizedBox(
        height: 48.h,
        child: ButtonSolid(
          text: text,
          textColor: secondary ? AppColors.gray700 : AppColors.white,
          boxColor: secondary
              ? AppColors.gray100
              : onTap == null
              ? AppColors.gray400
              : AppColors.black,
          padding: EdgeInsets.zero,
          onTap: onTap,
        ),
      );

  Widget _buildTypeSelector() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('유형', style: AppTypography.body2.copyWith(color: AppColors.gray700)),
      SizedBox(height: 8.h),
      Wrap(
        spacing: 8.w,
        runSpacing: 8.h,
        children: [
          for (final type in KeywordType.values)
            Semantics(
              button: true,
              selected: _selectedType == type,
              enabled: !_busy,
              child: GestureDetector(
                key: ValueKey('keyword-type-${type.name}'),
                behavior: HitTestBehavior.opaque,
                onTap: _busy
                    ? null
                    : () => setState(() {
                        _selectedType = type;
                        _typeChanged = true;
                        _typeError = null;
                      }),
                child: FilterChipWidget(
                  text: type.apiValue,
                  textColor: _selectedType == type
                      ? AppColors.white
                      : AppColors.gray800,
                  backgroundColor: _selectedType == type
                      ? AppColors.gray900
                      : AppColors.white,
                  outlineColor: _selectedType == type
                      ? AppColors.gray900
                      : AppColors.lineStrong,
                ),
              ),
            ),
        ],
      ),
      if (_typeError != null) ...[
        SizedBox(height: 8.h),
        Text(
          _typeError!,
          style: AppTypography.caption1.copyWith(color: AppColors.error),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _toast,
    overlayChildBuilder: (context) => Positioned(
      left: 20.w,
      right: 20.w,
      bottom: _toastBottom,
      child: IgnorePointer(
        child: Semantics(
          liveRegion: true,
          child: Material(
            type: MaterialType.transparency,
            child: AppToastContent(
              message: _toastMessage,
              isError: true,
              maxLines: 4,
            ),
          ),
        ),
      ),
    ),
    child: _buildSheet(),
  );

  Widget _buildSheet() => ListenableBuilder(
    listenable: AuthState.instance,
    builder: (context, _) {
      if (!_authorized) return const SizedBox.shrink();
      return PopScope(
        canPop: !_busy,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 64.h,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Center(
                          child: Text(
                            _editing ? '키워드 수정' : '키워드 추가',
                            style: AppTypography.title4,
                          ),
                        ),
                        Positioned(
                          right: 8.w,
                          child: IconButton(
                            tooltip: _editing ? '키워드 삭제' : '닫기',
                            onPressed: _busy
                                ? null
                                : _editing
                                ? (_detail == null || _loadingDetail
                                      ? null
                                      : _delete)
                                : () => Navigator.pop(context),
                            icon: SvgPicture.asset(
                              _editing
                                  ? 'assets/icons/delete.svg'
                                  : 'assets/icons/close.svg',
                              width: 24.r,
                              height: 24.r,
                              colorFilter: const ColorFilter.mode(
                                AppColors.gray900,
                                BlendMode.srcIn,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 20.h),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        KeywordNameField(
                          controller: _controller,
                          focusNode: _focusNode,
                          error: _error,
                          readOnly: _busy,
                        ),
                        SizedBox(height: 16.h),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _buildTypeSelector(),
                        ),
                        if (_editing && !_loadingDetail && _detail == null)
                          TextButton(
                            onPressed: _loadDetail,
                            child: const Text('상세 정보 다시 불러오기'),
                          ),
                        SizedBox(height: 24.h),
                        Row(
                          children: [
                            if (_editing) ...[
                              Expanded(
                                flex: 3,
                                child: _button(
                                  '취소',
                                  _busy ? null : () => Navigator.pop(context),
                                  secondary: true,
                                ),
                              ),
                              SizedBox(width: 8.w),
                            ],
                            Expanded(
                              flex: 5,
                              child: _button(
                                _busy
                                    ? '처리 중…'
                                    : _editing
                                    ? '저장하기'
                                    : '추가하기',
                                _busy ||
                                        _loadingDetail ||
                                        (_editing && _detail == null)
                                    ? null
                                    : _save,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
