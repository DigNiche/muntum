import 'dart:io';
import 'package:flutter/foundation.dart';

import 'package:dotted_decoration/dotted_decoration.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/components/popup_widget.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/models/feed_content.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_image_field.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_program_search_sheet.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_program_tile.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/utils/app_toast.dart';
import 'package:muntum/utils/image_upload_format.dart';
import 'package:muntum/api/api_exception.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/services/editor_pick_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/utils/editor_pick_image_validation.dart';

class EditorPickEditScreen extends StatefulWidget {
  const EditorPickEditScreen({
    super.key,
    this.programService,
    this.imagePicker,
    this.imagePreparer,
    this.editorService,
    this.editorPickId,
  });

  final ProgramService? programService;
  final ImagePicker? imagePicker;
  final Future<PreparedUploadImage> Function(String)? imagePreparer;
  final EditorPickService? editorService;
  final String? editorPickId;

  @override
  State<EditorPickEditScreen> createState() => _EditorPickEditScreenState();
}

class _EditorPickEditScreenState extends State<EditorPickEditScreen> {
  static const _maxPrograms = 5;
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _programs = <ProgramModel>[];
  late final ProgramService _programService;
  late final ImagePicker _imagePicker;
  PreparedUploadImage? _image;
  bool _isPicking = false;
  bool _searchOpen = false;
  bool _saving = false;
  bool _loadingDetail = false;
  String? _detailError;
  String? _imageUrl;
  int _requestId = 0;
  late final EditorPickService _editorService;
  String? _owner;
  bool _hadAccess = false;
  EditorPickData? _savedPick;
  bool _confirmingLeave = false;
  bool _allowPop = false;

  bool get _authorized =>
      AuthState.instance.isLoggedIn && AuthState.instance.isAdmin;
  String? get _currentOwner =>
      AuthState.instance.userId ?? AuthState.instance.accessToken;
  bool get _editing => widget.editorPickId != null;

  bool get _hasUnsavedChanges {
    final saved = _savedPick;
    if (!_editing ||
        !_authorized ||
        saved == null ||
        _loadingDetail ||
        _detailError != null) {
      return false;
    }
    return _title.text.trim() != saved.title.trim() ||
        _description.text.trim() != saved.description.trim() ||
        _image != null ||
        _imageUrl != saved.imageUrl ||
        !listEquals(
          _programs.map((program) => program.id).toList(),
          saved.programs
              .map((item) => item.source)
              .nonNulls
              .map((program) => program.id)
              .toList(),
        );
  }

  Future<void> _attemptClose() async {
    if (_saving || _confirmingLeave) return;
    if (!_hasUnsavedChanges) {
      // Text can be reverted before the scheduled PopScope rebuild runs.
      // Wait for that frame so maybePop cannot re-enter this callback forever.
      await WidgetsBinding.instance.endOfFrame;
      if (mounted && !_saving) {
        if (_hasUnsavedChanges) {
          await _attemptClose();
        } else {
          await Navigator.maybePop(context);
        }
      }
      return;
    }
    FocusScope.of(context).unfocus();
    final owner = _currentOwner;
    _confirmingLeave = true;
    try {
      final leave = await showConfirmationPopupWidget(
        context: context,
        title: '페이지를 나갈까요?',
        description: '수정 중인 내용이 저장되지 않습니다.',
        confirmText: '나가기',
      );
      if (!mounted ||
          !leave ||
          _saving ||
          !_authorized ||
          owner != _currentOwner) {
        return;
      }
      setState(() => _allowPop = true);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.of(context).pop();
    } finally {
      _confirmingLeave = false;
    }
  }

  bool get _canRegister =>
      !_isPicking &&
      _authorized &&
      !_saving &&
      !_loadingDetail &&
      _detailError == null &&
      (_image != null || _imageUrl?.isNotEmpty == true) &&
      _title.text.trim().isNotEmpty &&
      _title.text.trim().length <= 100 &&
      _description.text.trim().isNotEmpty &&
      _description.text.trim().length <= 5000 &&
      _programs.isNotEmpty &&
      _programs.length <= 5 &&
      _programs.every(
        (program) => program.status != 'HIDDEN' && program.status != 'DELETED',
      );

  @override
  void initState() {
    super.initState();
    _programService = widget.programService ?? ProgramService();
    _imagePicker = widget.imagePicker ?? ImagePicker();
    _editorService = widget.editorService ?? EditorPickService();
    _owner = _currentOwner;
    _hadAccess = _authorized;
    AuthState.instance.addListener(_authChanged);
    _title.addListener(_changed);
    _description.addListener(_changed);
    if (_editing && _authorized) _loadDetail();
  }

  void _authChanged() {
    if (_hadAccess == _authorized && _owner == _currentOwner) return;
    _hadAccess = _authorized;
    _requestId++;
    _owner = _currentOwner;
    _savedPick = null;
    _allowPop = false;
    _title.clear();
    _description.clear();
    final detachedImage = _image;
    setState(() {
      _programs.clear();
      _imageUrl = null;
      _image = null;
      _loadingDetail = false;
      _detailError = null;
    });
    if (!_saving) _deleteTemporaryImage(detachedImage);
    if (_authorized && _editing) _loadDetail();
  }

  Future<void> _loadDetail() async {
    if (!_authorized) return;
    final request = ++_requestId;
    final owner = _currentOwner;
    setState(() {
      _loadingDetail = true;
      _detailError = null;
    });
    try {
      final pick = await _editorService.fetchDetail(
        widget.editorPickId!,
        manager: true,
      );
      if (!mounted ||
          request != _requestId ||
          !_authorized ||
          owner != _currentOwner) {
        return;
      }
      _title.text = pick.title;
      _description.text = pick.description;
      setState(() {
        _savedPick = pick;
        _imageUrl = pick.imageUrl;
        _programs
          ..clear()
          ..addAll(pick.programs.map((item) => item.source).nonNulls);
      });
    } catch (error) {
      if (mounted && request == _requestId) {
        setState(
          () => _detailError = error is ApiException
              ? error.message
              : '에디터픽을 불러오지 못했어요.',
        );
      }
    } finally {
      if (mounted && request == _requestId) {
        setState(() => _loadingDetail = false);
      }
    }
  }

  Future<void> _submit() async {
    if (!_canRegister) return;
    FocusScope.of(context).unfocus();
    final owner = _currentOwner;
    final uploadImage = _image;
    setState(() => _saving = true);
    try {
      await _editorService.save(
        id: widget.editorPickId,
        title: _title.text,
        description: _description.text,
        programIds: _programs.map((item) => item.id).toList(),
        imagePath: uploadImage?.path,
      );
      if (!mounted || !_authorized || owner != _currentOwner) return;
      setState(() => _allowPop = true);
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted && _authorized && owner == _currentOwner) {
        showAppToast(
          context,
          error is ApiException ? error.message : '에디터픽을 저장하지 못했어요.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
      if (!mounted || !identical(_image, uploadImage)) {
        _deleteTemporaryImage(uploadImage);
      }
    }
  }

  void _changed() => setState(() {});

  void _deleteTemporaryImage(PreparedUploadImage? image) {
    if (image?.isTemporary == true) File(image!.path).delete().ignore();
  }

  Future<void> _pickImage() async {
    if (!_authorized ||
        _saving ||
        _isPicking ||
        _image != null ||
        _imageUrl?.isNotEmpty == true) {
      return;
    }
    setState(() => _isPicking = true);
    final owner = _currentOwner;
    try {
      final selected = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
      );
      if (!mounted ||
          selected == null ||
          !_authorized ||
          owner != _currentOwner) {
        return;
      }
      final prepared = await (widget.imagePreparer ?? prepareImageForUpload)(
        selected.path,
      );
      try {
        await validateEditorPickImage(prepared.path);
      } catch (_) {
        _deleteTemporaryImage(prepared);
        rethrow;
      }
      if (!mounted || !_authorized || owner != _currentOwner) {
        _deleteTemporaryImage(prepared);
        return;
      }
      setState(() => _image = prepared);
    } catch (error) {
      if (mounted) {
        showAppToast(
          context,
          error is FormatException
              ? error.message
              : supportedUploadImageMessage,
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  void _removeImage() {
    _deleteTemporaryImage(_image);
    setState(() {
      _image = null;
      _imageUrl = null;
    });
  }

  Future<void> _addProgram() async {
    if (!_authorized ||
        _saving ||
        _searchOpen ||
        _programs.length >= _maxPrograms) {
      return;
    }
    FocusScope.of(context).unfocus();
    _searchOpen = true;
    final owner = _currentOwner;
    try {
      final selected = await showEditorPickProgramSearch(
        context,
        service: _programService,
        selectedIds: _programs.map((program) => program.id).toSet(),
        loadOptions: widget.programService == null
            ? _editorService.fetchProgramOptions
            : null,
      );
      if (!mounted ||
          !_authorized ||
          owner != _currentOwner ||
          selected == null ||
          _programs.any((program) => program.id == selected.id)) {
        return;
      }
      setState(() => _programs.add(selected));
    } finally {
      _searchOpen = false;
    }
  }

  @override
  void dispose() {
    AuthState.instance.removeListener(_authChanged);
    _requestId++;
    _title.dispose();
    _description.dispose();
    if (!_saving) _deleteTemporaryImage(_image);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _allowPop || (!_saving && !_hasUnsavedChanges),
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _attemptClose();
    },
    child: Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppBarWidget(
              centerType: AppBarCenterType.text,
              center: _editing ? '에디터픽 수정' : '에디터픽 등록',
              leadingIcon: 'arrow_left.svg',
              onLeadingTap: _saving ? null : _attemptClose,
            ),
            Expanded(
              child: ColoredBox(
                color: AppColors.backgroundNormal,
                child: !_authorized
                    ? const Center(child: Text('관리자만 이용할 수 있어요.'))
                    : _loadingDetail
                    ? Padding(
                        padding: EdgeInsets.all(20.r),
                        child: SkeletonBlock(height: 350.h),
                      )
                    : _detailError != null
                    ? Center(
                        child: TextButton(
                          onPressed: _loadDetail,
                          child: Text('$_detailError\n다시 시도'),
                        ),
                      )
                    : AbsorbPointer(
                        absorbing: _saving,
                        child: LayoutBuilder(
                          builder: (context, constraints) => SingleChildScrollView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: constraints.maxHeight,
                              ),
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  20.w,
                                  16.h,
                                  20.w,
                                  24.h + MediaQuery.paddingOf(context).bottom,
                                ),
                                child: Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        _EditorPickSection(
                                          title: '대표 이미지',
                                          children: [
                                            Align(
                                              alignment: Alignment.centerLeft,
                                              child: EditorPickImageField(
                                                imagePath: _image?.path,
                                                imageUrl: _imageUrl,
                                                isPicking: _isPicking,
                                                onAdd: _pickImage,
                                                onRemove: _removeImage,
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: 12.h),
                                        _EditorPickSection(
                                          title: '기본내용',
                                          children: [
                                            _EditorPickTextField(
                                              controller: _title,
                                              label: '타이틀',
                                              hint: '타이틀을 입력해주세요.',
                                              maxLength: 100,
                                            ),
                                            SizedBox(height: 16.h),
                                            _EditorPickTextField(
                                              controller: _description,
                                              label: '설명',
                                              hint: '설명을 입력해주세요.',
                                              maxLength: 5000,
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: 12.h),
                                        _EditorPickSection(
                                          title:
                                              '프로그램 정보 (${_programs.length}/$_maxPrograms)',
                                          children: [
                                            for (final program in _programs)
                                              Padding(
                                                padding: EdgeInsets.only(
                                                  bottom: 16.h,
                                                ),
                                                child: EditorPickProgramTile(
                                                  program: program,
                                                  onRemove: () => setState(
                                                    () => _programs.removeWhere(
                                                      (item) =>
                                                          item.id == program.id,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            if (_programs.length < _maxPrograms)
                                              _AddProgramButton(
                                                onTap: _addProgram,
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    Padding(
                                      padding: EdgeInsets.only(top: 48.h),
                                      child: ButtonSolid(
                                        text: _saving
                                            ? '저장 중'
                                            : _editing
                                            ? '저장하기'
                                            : '등록하기',
                                        textColor: _canRegister
                                            ? AppColors.white
                                            : AppColors.gray400,
                                        boxColor: _canRegister
                                            ? AppColors.black
                                            : AppColors.gray200,
                                        onTap: _canRegister ? _submit : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _EditorPickSection extends StatelessWidget {
  const _EditorPickSection({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(16.r),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(12.r),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: AppTypography.headline3.copyWith(color: AppColors.gray900),
        ),
        SizedBox(height: 16.h),
        ...children,
      ],
    ),
  );
}

class _EditorPickTextField extends StatelessWidget {
  const _EditorPickTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.maxLength,
  });
  final TextEditingController controller;
  final String label;
  final String hint;
  final int maxLength;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: AppTypography.caption1.copyWith(color: AppColors.gray700),
      ),
      SizedBox(height: 8.h),
      TextField(
        controller: controller,
        minLines: 5,
        maxLines: 5,
        maxLength: maxLength,
        style: AppTypography.body3,
        decoration: InputDecoration(
          hintText: hint,
          counterText: '',
          hintStyle: AppTypography.body3.copyWith(color: AppColors.gray400),
          contentPadding: EdgeInsets.all(14.r),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8.r),
            borderSide: const BorderSide(color: AppColors.lineStrong),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8.r),
            borderSide: const BorderSide(color: AppColors.gray900),
          ),
        ),
      ),
    ],
  );
}

class _AddProgramButton extends StatelessWidget {
  const _AddProgramButton({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8.r),
    child: Container(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      decoration: DottedDecoration(
        color: AppColors.lineStrong,
        borderRadius: BorderRadius.circular(8.r),
        shape: Shape.box,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add, size: 18.r, color: AppColors.gray900),
          SizedBox(width: 8.w),
          Text(
            '프로그램 추가',
            style: AppTypography.button3.copyWith(color: AppColors.gray900),
          ),
        ],
      ),
    ),
  );
}
