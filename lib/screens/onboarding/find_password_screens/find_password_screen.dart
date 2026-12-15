import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/svg.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/screens/mypage/common/profile_screen.dart';
import 'package:muntum/screens/onboarding/components/text_field_widget.dart';
import 'package:muntum/screens/onboarding/find_password_screens/verification_code_screen.dart';
import 'package:muntum/services/auth_service.dart';

class FindPasswordScreen extends StatefulWidget {
  const FindPasswordScreen({super.key});

  @override
  State<FindPasswordScreen> createState() => _FindPasswordScreenState();
}

class _FindPasswordScreenState extends State<FindPasswordScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _isError = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      setState(() {});
    });
    _controller.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: AppColors.backgroundDark,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 50.h),
            AppBarWidget(
              centerType: AppBarCenterType.none,
              leadingIcon: 'arrow_left.svg',
              leadingColor: AppColors.gray200,
              onLeadingTap: () {
                Navigator.pop(context);
              },
            ),
            SizedBox(height: 32.h),
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20.w),
                  child: Column(
                    children: [
                      Align(
                        alignment: AlignmentGeometry.centerLeft,
                        child: Text(
                          "비밀번호 찾기",
                          style: AppTypography.display.copyWith(
                            color: AppColors.gray200,
                          ),
                        ),
                      ),
                      SizedBox(height: 30.h),
                      TextFieldWidget(
                        hintText: '가입한 이메일 주소를 입력해주세요.',
                        controller: _controller,
                        obscureText: false,
                        isError: _isError,
                        focusNode: _focusNode,
                        suffixIcon:
                            _focusNode.hasFocus && _controller.text != ''
                            ? GestureDetector(
                                onTap: () {
                                  _controller.clear();
                                },
                                child: SvgPicture.asset(
                                  'assets/icons/circle_close.svg',
                                  width: 20.w,
                                  colorFilter: const ColorFilter.mode(
                                    AppColors.gray600,
                                    BlendMode.srcIn,
                                  ),
                                ),
                              )
                            : null,
                        errorText: '가입되지 않은 이메일 입니다.',
                        keyboardType: TextInputType.emailAddress,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20.0.w),
              child: ButtonSolid(
                text: '다음으로',
                textColor: _controller.text != ''
                    ? AppColors.gray900
                    : AppColors.gray700,
                boxColor: _controller.text != ''
                    ? AppColors.primary400
                    : Color(0x1AF5F5F3),
                onTap: _requestCode,
              ),
            ),
            SizedBox(height: 80.h),
          ],
        ),
      ),
    );
  }

  Future<void> _requestCode() async {
    final email = _controller.text.trim();
    if (email.isEmpty || _isLoading) return;
    setState(() {
      _isLoading = true;
      _isError = false;
    });
    try {
      final result = await AuthService().requestPasswordCode(email);
      if (!mounted) return;
      pushToScreen(
        context,
        VerificationCodeScreen(
          email: email,
          expiresIn: result.expiresIn,
          resendAfter: result.resendAfter,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isError = true);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}
