import 'dart:io';

import 'package:dotted_decoration/dotted_decoration.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_image_field.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_program_search_sheet.dart';
import 'package:muntum/screens/mypage/manager/components/editor_pick_program_tile.dart';
import 'package:muntum/services/program_service.dart';
import 'package:muntum/utils/app_toast.dart';
import 'package:muntum/utils/image_upload_format.dart';

class EditorPickEditScreen extends StatefulWidget {
  const EditorPickEditScreen({
    super.key,
    this.programService,
    this.imagePicker,
    this.imagePreparer,
  });

  final ProgramService? programService;
  final ImagePicker? imagePicker;
  final Future<PreparedUploadImage> Function(String)? imagePreparer;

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

  bool get _canRegister =>
      !_isPicking &&
      _image != null &&
      _title.text.trim().isNotEmpty &&
      _description.text.trim().isNotEmpty &&
      _programs.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _programService = widget.programService ?? ProgramService();
    _imagePicker = widget.imagePicker ?? ImagePicker();
    _title.addListener(_changed);
    _description.addListener(_changed);
  }

  void _changed() => setState(() {});

  void _deleteTemporaryImage(PreparedUploadImage? image) {
    if (image?.isTemporary == true) File(image!.path).delete().ignore();
  }

  Future<void> _pickImage() async {
    if (_isPicking || _image != null) return;
    setState(() => _isPicking = true);
    try {
      final selected = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
      );
      if (!mounted || selected == null) return;
      final prepared = await (widget.imagePreparer ?? prepareImageForUpload)(
        selected.path,
      );
      if (!mounted) {
        _deleteTemporaryImage(prepared);
        return;
      }
      setState(() => _image = prepared);
    } catch (_) {
      if (mounted) {
        showAppToast(context, supportedUploadImageMessage, isError: true);
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  void _removeImage() {
    _deleteTemporaryImage(_image);
    setState(() => _image = null);
  }

  Future<void> _addProgram() async {
    if (_searchOpen || _programs.length >= _maxPrograms) return;
    FocusScope.of(context).unfocus();
    _searchOpen = true;
    try {
      final selected = await showEditorPickProgramSearch(
        context,
        service: _programService,
        selectedIds: _programs.map((program) => program.id).toSet(),
      );
      if (!mounted ||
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
    _title.dispose();
    _description.dispose();
    _deleteTemporaryImage(_image);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.white,
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          AppBarWidget(
            centerType: AppBarCenterType.text,
            center: '에디터픽 등록',
            leadingIcon: 'arrow_left.svg',
            onLeadingTap: () => Navigator.maybePop(context),
          ),
          Expanded(
            child: ColoredBox(
              color: AppColors.backgroundNormal,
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _EditorPickSection(
                                title: '대표 이미지',
                                children: [
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: EditorPickImageField(
                                      imagePath: _image?.path,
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
                                  ),
                                  SizedBox(height: 16.h),
                                  _EditorPickTextField(
                                    controller: _description,
                                    label: '설명',
                                    hint: '설명을 입력해주세요.',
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
                                      padding: EdgeInsets.only(bottom: 16.h),
                                      child: EditorPickProgramTile(
                                        program: program,
                                        onRemove: () => setState(
                                          () => _programs.removeWhere(
                                            (item) => item.id == program.id,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (_programs.length < _maxPrograms)
                                    _AddProgramButton(onTap: _addProgram),
                                ],
                              ),
                            ],
                          ),
                          Padding(
                            padding: EdgeInsets.only(top: 48.h),
                            child: ButtonSolid(
                              text: '등록하기',
                              textColor: _canRegister
                                  ? AppColors.white
                                  : AppColors.gray400,
                              boxColor: _canRegister
                                  ? AppColors.black
                                  : AppColors.gray200,
                              onTap: _canRegister
                                  ? () => showAppToast(
                                      context,
                                      '에디터픽 등록 API는 아직 연결되지 않았어요.',
                                    )
                                  : null,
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
        ],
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
  });
  final TextEditingController controller;
  final String label;
  final String hint;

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
        style: AppTypography.body3,
        decoration: InputDecoration(
          hintText: hint,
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
