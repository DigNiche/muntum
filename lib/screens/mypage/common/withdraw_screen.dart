import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/components/appbar.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/components/popup_widget.dart';
import 'package:muntum/constants/border_radius.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/models/auth_models.dart';
import 'package:muntum/screens/onboarding/initial_screen.dart';
import 'package:muntum/services/apple_auth_service.dart';
import 'package:muntum/services/kakao_auth_service.dart';
import 'package:muntum/services/user_service.dart';
import 'package:muntum/services/withdrawal_session.dart';
import 'package:muntum/utils/app_toast.dart';

const _withdrawalDescription =
    '계정 정보는 삭제되며 복구할 수 없습니다.\n'
    '일부 활동 기록은 익명 처리되어 보관됩니다.';

Future<void> _completeWithdrawal(BuildContext? context) async {
  // A storage failure after HTTP success must never repeat the deletion request.
  final storageCleaned = await WithdrawalSession.clear();
  if (context == null || !context.mounted) return;
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(
      builder: (_) => WithdrawCompleteScreen(cleanupPending: !storageCleaned),
    ),
    (route) => false,
  );
}

Future<WithdrawalFailureAction> _handleWithdrawalFailure(
  BuildContext context,
  Object error, {
  bool passwordErrorInline = false,
}) async {
  final failure = await WithdrawalFailure.resolve(error);
  if (!context.mounted) return failure.action;
  if (failure.action == WithdrawalFailureAction.signIn) {
    await WithdrawalSession.clear();
    if (!context.mounted) return failure.action;
    final navigator = Navigator.of(context);
    showAppToast(context, failure.message, isError: true);
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const InitialScreen()),
      (route) => false,
    );
  } else if (!passwordErrorInline ||
      failure.action != WithdrawalFailureAction.password) {
    showAppToast(context, failure.message, isError: true);
  }
  return failure.action;
}

class WithdrawScreen extends StatelessWidget {
  const WithdrawScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: TokenStore.instance.readAuthProvider(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            backgroundColor: AppColors.white,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 50.h),
                AppBarWidget(
                  centerType: AppBarCenterType.text,
                  center: '회원 탈퇴',
                  leadingIcon: 'arrow_left.svg',
                  onLeadingTap: () => Navigator.pop(context),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 0),
                  child: Text(
                    '안전한 탈퇴를 위해\n본인확인이 필요해요.',
                    style: AppTypography.title1.copyWith(
                      color: AppColors.black,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        return switch (snapshot.data) {
          'APPLE' => const WithdrawAppleScreen(),
          'KAKAO' => const WithdrawKakaoScreen(),
          _ => const WithdrawPasswordScreen(),
        };
      },
    );
  }
}

class WithdrawAppleScreen extends StatefulWidget {
  const WithdrawAppleScreen({super.key, this.appleAuthService});

  final AppleAuthService? appleAuthService;

  @override
  State<WithdrawAppleScreen> createState() => _WithdrawAppleScreenState();
}

class _WithdrawAppleScreenState extends State<WithdrawAppleScreen> {
  bool _isAuthenticating = false;
  bool _isWithdrawing = false;

  Future<void> _authenticateWithApple() async {
    if (_isAuthenticating || _isWithdrawing) return;
    setState(() => _isAuthenticating = true);
    try {
      final authorization =
          await (widget.appleAuthService ?? AppleAuthService()).authorize();
      if (!mounted) return;
      await _showWithdrawConfirmation(authorization);
    } on SignInWithAppleAuthorizationException catch (error) {
      if (!mounted || error.code == AuthorizationErrorCode.canceled) return;
      showAppToast(context, 'Apple 본인인증에 실패했습니다. 다시 시도해주세요.', isError: true);
    } catch (_) {
      if (!mounted) return;
      showAppToast(context, 'Apple 본인인증에 실패했습니다. 다시 시도해주세요.', isError: true);
    } finally {
      if (mounted) setState(() => _isAuthenticating = false);
    }
  }

  Future<void> _showWithdrawConfirmation(
    SocialLoginRequest authorization,
  ) async {
    final confirmed = await showConfirmationPopupWidget(
      context: context,
      title: '정말 탈퇴하시겠습니까?',
      description: _withdrawalDescription,
      descriptionMaxLines: null,
      confirmText: '탈퇴하기',
      confirmColor: AppColors.error,
    );
    if (mounted && confirmed) await _withdraw(authorization);
  }

  Future<void> _withdraw(SocialLoginRequest authorization) async {
    if (_isWithdrawing) return;
    setState(() => _isWithdrawing = true);
    try {
      await (widget.appleAuthService ?? AppleAuthService()).withdraw(
        authorization: authorization,
      );
    } catch (error) {
      if (mounted) await _handleWithdrawalFailure(context, error);
      if (mounted) setState(() => _isWithdrawing = false);
      return;
    }
    await _completeWithdrawal(mounted ? context : null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 50.h),
          AppBarWidget(
            centerType: AppBarCenterType.text,
            leadingIcon: 'arrow_left.svg',
            center: '회원 탈퇴',
            onLeadingTap: () => Navigator.pop(context),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 0),
            child: Text(
              '안전한 탈퇴를 위해\n본인확인이 필요해요.',
              style: AppTypography.title1.copyWith(color: AppColors.black),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 40.h, 20.w, 0),
            child: ButtonSolid(
              leading: Text(
                '',
                style: TextStyle(
                  color: AppColors.black,
                  fontSize: 20.sp,
                  height: 1,
                ),
              ),
              text: _isAuthenticating || _isWithdrawing
                  ? 'Apple로 확인 중...'
                  : 'Apple로 본인인증',
              textColor: AppColors.black,
              boxColor: AppColors.white,
              border: BoxBorder.all(color: AppColors.gray200, width: 1.w),
              onTap: _isAuthenticating || _isWithdrawing
                  ? null
                  : _authenticateWithApple,
            ),
          ),
        ],
      ),
    );
  }
}

class WithdrawKakaoScreen extends StatefulWidget {
  const WithdrawKakaoScreen({
    super.key,
    this.kakaoAuthService,
    this.userService,
  });

  final KakaoAuthService? kakaoAuthService;
  final UserService? userService;

  @override
  State<WithdrawKakaoScreen> createState() => _WithdrawKakaoScreenState();
}

class _WithdrawKakaoScreenState extends State<WithdrawKakaoScreen> {
  bool _isAuthenticating = false;
  bool _isWithdrawing = false;

  Future<void> _authenticateWithKakao() async {
    if (_isAuthenticating || _isWithdrawing) return;
    setState(() => _isAuthenticating = true);
    try {
      final authorization =
          await (widget.kakaoAuthService ?? KakaoAuthService())
              .authorizeForWithdrawal();
      if (!mounted) return;
      final confirmed = await showConfirmationPopupWidget(
        context: context,
        title: '정말 탈퇴하시겠습니까?',
        description: _withdrawalDescription,
        descriptionMaxLines: null,
        confirmText: '탈퇴하기',
        confirmColor: AppColors.error,
      );
      if (!mounted || !confirmed) return;
      await _withdraw(authorization.token);
    } on KakaoLoginCanceledException {
      // Cancelling authentication must leave the account and session unchanged.
    } on KakaoLoginException catch (error) {
      if (mounted) showAppToast(context, error.message, isError: true);
    } catch (_) {
      if (mounted) {
        showAppToast(context, '카카오 본인인증에 실패했어요. 다시 시도해주세요.', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isAuthenticating = false);
    }
  }

  Future<void> _withdraw(String token) async {
    setState(() => _isWithdrawing = true);
    try {
      // The backend validates this account and unlinks Kakao. Never unlink here.
      await (widget.userService ?? UserService()).withdrawWithKakao(
        token: token,
      );
    } catch (error) {
      if (mounted) await _handleWithdrawalFailure(context, error);
      if (mounted) setState(() => _isWithdrawing = false);
      return;
    }
    await _completeWithdrawal(mounted ? context : null);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.white,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 50.h),
        AppBarWidget(
          centerType: AppBarCenterType.text,
          leadingIcon: 'arrow_left.svg',
          center: '회원 탈퇴',
          onLeadingTap: _isWithdrawing ? null : () => Navigator.pop(context),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 0),
          child: Text(
            '안전한 탈퇴를 위해\n본인확인이 필요해요.',
            style: AppTypography.title1.copyWith(color: AppColors.black),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20.w, 40.h, 20.w, 0),
          child: ButtonSolid(
            leading: SvgPicture.asset(
              'assets/icons/kakao_login.svg',
              width: 16.r,
              height: 16.r,
            ),
            text: _isWithdrawing
                ? '탈퇴 처리 중...'
                : _isAuthenticating
                ? '카카오로 확인 중...'
                : '카카오로 본인인증',
            textColor: AppColors.black,
            boxColor: const Color(0xFFFEE500),
            onTap: _isAuthenticating || _isWithdrawing
                ? null
                : _authenticateWithKakao,
          ),
        ),
      ],
    ),
  );
}

class WithdrawPasswordScreen extends StatefulWidget {
  const WithdrawPasswordScreen({super.key, this.userService});

  final UserService? userService;

  @override
  State<WithdrawPasswordScreen> createState() => _WithdrawPasswordScreenState();
}

class _WithdrawPasswordScreenState extends State<WithdrawPasswordScreen> {
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _passwordFocusNode = FocusNode();
  bool _obscureText = true;
  bool _isError = false;
  bool _isConfirming = false;
  bool _isWithdrawing = false;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(() => setState(() => _isError = false));
    _passwordFocusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  bool get _canContinue =>
      _passwordController.text.isNotEmpty && !_isConfirming && !_isWithdrawing;

  Future<void> _confirmWithdraw() async {
    if (!_canContinue) return;
    setState(() {
      _isConfirming = true;
      _isError = false;
    });

    _passwordFocusNode.unfocus();
    final password = _passwordController.text;
    final confirmed = await showConfirmationPopupWidget(
      context: context,
      title: '정말 탈퇴하시겠습니까?',
      description: _withdrawalDescription,
      descriptionMaxLines: null,
      confirmText: '탈퇴하기',
      confirmColor: AppColors.error,
    );
    if (!mounted) return;
    setState(() => _isConfirming = false);
    if (confirmed) await _withdraw(password);
  }

  Future<void> _withdraw(String password) async {
    if (_isWithdrawing) return;
    setState(() => _isWithdrawing = true);
    try {
      await (widget.userService ?? UserService()).withdraw(password: password);
    } catch (error) {
      if (!mounted) return;
      final action = await _handleWithdrawalFailure(
        context,
        error,
        passwordErrorInline: true,
      );
      if (mounted && action == WithdrawalFailureAction.password) {
        setState(() => _isError = true);
        _passwordFocusNode.requestFocus();
      }
      if (mounted) setState(() => _isWithdrawing = false);
      return;
    }
    await _completeWithdrawal(mounted ? context : null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppColors.white,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 50.h),
          AppBarWidget(
            centerType: AppBarCenterType.text,
            leadingIcon: 'arrow_left.svg',
            center: '회원 탈퇴',
            onLeadingTap: () => Navigator.pop(context),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 48.h, 20.w, 0),
            child: Text(
              '가입한 계정의\n비밀번호를 입력해 주세요.',
              style: AppTypography.title3.copyWith(color: AppColors.gray900),
            ),
          ),
          SizedBox(height: 48.h),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w),
            child: _WithdrawPasswordField(
              controller: _passwordController,
              focusNode: _passwordFocusNode,
              obscureText: _obscureText,
              isError: _isError,
              onVisibilityTap: () {
                setState(() => _obscureText = !_obscureText);
              },
              onClearTap: () => _passwordController.clear(),
            ),
          ),
          const Spacer(),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 48.h),
            child: ButtonSolid(
              text: _isWithdrawing ? '탈퇴 처리 중...' : '확인',
              textColor: _canContinue ? AppColors.white : AppColors.gray400,
              boxColor: _canContinue ? AppColors.black : AppColors.gray100,
              onTap: _canContinue ? _confirmWithdraw : null,
              padding: EdgeInsets.symmetric(vertical: 14.h),
            ),
          ),
        ],
      ),
    );
  }
}

class _WithdrawPasswordField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool obscureText;
  final bool isError;
  final VoidCallback onVisibilityTap;
  final VoidCallback onClearTap;

  const _WithdrawPasswordField({
    required this.controller,
    required this.focusNode,
    required this.obscureText,
    required this.isError,
    required this.onVisibilityTap,
    required this.onClearTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasText = controller.text.isNotEmpty;
    final borderColor = isError
        ? AppColors.error.withValues(alpha: 0.65)
        : focusNode.hasFocus
        ? AppColors.primary400
        : AppColors.lineStrong;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 48.h,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            obscureText: obscureText,
            cursorColor: AppColors.gray900,
            style: AppTypography.body1.copyWith(color: AppColors.gray900),
            decoration: InputDecoration(
              hintText: '비밀번호를 입력해 주세요.',
              hintStyle: AppTypography.body1.copyWith(color: AppColors.gray300),
              filled: true,
              fillColor: AppColors.white,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16.w,
                vertical: 12.h,
              ),
              suffixIcon: Padding(
                padding: EdgeInsets.only(right: 12.w),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasText)
                      GestureDetector(
                        onTap: onClearTap,
                        child: SvgPicture.asset(
                          'assets/icons/circle_close.svg',
                          width: 20.w,
                          colorFilter: const ColorFilter.mode(
                            AppColors.gray400,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    if (!isError) ...[
                      if (hasText) SizedBox(width: 10.w),
                      GestureDetector(
                        onTap: onVisibilityTap,
                        child: SvgPicture.asset(
                          obscureText
                              ? 'assets/icons/visibility-false.svg'
                              : 'assets/icons/visibility.svg',
                          width: 20.w,
                          colorFilter: const ColorFilter.mode(
                            AppColors.gray400,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppBorderRadius.radius_8),
                borderSide: BorderSide(color: borderColor, width: 1.5.w),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppBorderRadius.radius_8),
                borderSide: BorderSide(color: borderColor, width: 1.5.w),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppBorderRadius.radius_8),
                borderSide: BorderSide(color: borderColor, width: 1.5.w),
              ),
            ),
          ),
        ),
        if (isError) ...[
          SizedBox(height: 8.h),
          Row(
            children: [
              SvgPicture.asset(
                'assets/icons/error.svg',
                width: 16.w,
                colorFilter: const ColorFilter.mode(
                  AppColors.error,
                  BlendMode.srcIn,
                ),
              ),
              SizedBox(width: 4.w),
              Text(
                '비밀번호가 일치하지 않아요',
                style: AppTypography.caption2.copyWith(color: AppColors.error),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class WithdrawCompleteScreen extends StatefulWidget {
  const WithdrawCompleteScreen({super.key, this.cleanupPending = false});

  final bool cleanupPending;

  @override
  State<WithdrawCompleteScreen> createState() => _WithdrawCompleteScreenState();
}

class _WithdrawCompleteScreenState extends State<WithdrawCompleteScreen> {
  bool _isFinishing = false;

  Future<void> _goToInitial() async {
    if (_isFinishing) return;
    setState(() => _isFinishing = true);
    // Retry only local cleanup; the server has already deleted the account.
    final storageCleaned =
        !widget.cleanupPending || await WithdrawalSession.clear();
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (!storageCleaned) {
      showAppToast(context, '탈퇴는 완료됐어요. 기기의 로그인 정보 정리가 필요해요.', isError: true);
    }
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const InitialScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: Column(
          children: [
            SizedBox(height: 50.h),
            const Spacer(),
            Text(
              '탈퇴가 완료됐어요',
              textAlign: TextAlign.center,
              style: AppTypography.title4.copyWith(color: AppColors.gray900),
            ),
            SizedBox(height: 8.h),
            Text(
              '그동안 문틈을 이용해주셔서 감사합니다.',
              textAlign: TextAlign.center,
              style: AppTypography.body2.copyWith(color: AppColors.gray500),
            ),
            if (widget.cleanupPending) ...[
              SizedBox(height: 20.h),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Text(
                  '회원탈퇴는 완료됐지만 기기의 로그인 정보 정리가 남아 있어요.\n'
                  '완료 버튼을 누르면 기기 정보 정리만 다시 시도해요.',
                  textAlign: TextAlign.center,
                  style: AppTypography.body3.copyWith(color: AppColors.gray700),
                ),
              ),
            ],
            const Spacer(),
            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 48.h),
              child: ButtonSolid(
                text: _isFinishing ? '정리 중...' : '완료',
                textColor: AppColors.white,
                boxColor: AppColors.black,
                onTap: _isFinishing ? null : _goToInitial,
                padding: EdgeInsets.symmetric(vertical: 14.h),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
